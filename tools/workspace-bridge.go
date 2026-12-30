// Linux-only helper for the microPi adapter. Build as a static executable.
// The host half exposes one model on a private per-run Unix socket. The
// sandbox half gives the CLI a loopback endpoint inside its network namespace.
package main

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/http/httputil"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"syscall"
	"time"
)

func must(err error) {
	if err != nil {
		log.Fatal(err)
	}
}

func server(h http.Handler) *http.Server {
	return &http.Server{Handler: h, ReadHeaderTimeout: 4 * time.Second, ReadTimeout: 30 * time.Second, WriteTimeout: 120 * time.Second, MaxHeaderBytes: 16384}
}

func inside(model string) {
	ln, err := net.Listen("tcp4", "127.0.0.1:18255")
	must(err)
	proxy := httputil.NewSingleHostReverseProxy(&url.URL{Scheme: "http", Host: "local"})
	proxy.Transport = &http.Transport{DialContext: func(ctx context.Context, _, _ string) (net.Conn, error) {
		return (&net.Dialer{}).DialContext(ctx, "unix", "/model.sock")
	}}
	go server(proxy).Serve(ln)
	must(os.MkdirAll("/tmp/.micropi/agent", 0700))
	cfg := fmt.Sprintf("{\"providers\":{\"radyard\":{\"baseUrl\":\"http://127.0.0.1:18255/v1\",\"api\":\"openai-completions\",\"apiKey\":\"local\",\"models\":[{\"id\":%q,\"name\":%q,\"contextWindow\":8192,\"maxTokens\":1024}]}}}", model, model)
	must(os.WriteFile("/tmp/.micropi/agent/models.json", []byte(cfg), 0600))
	cmd := exec.Command("/upi", "--model", "radyard/"+model, "--no-session", "--no-extensions", "--no-mcp", "--no-skills", "--no-approve", "--no-context-files", "--no-prompt-templates", "--tools", "read,write,edit,ls,find,grep", "-p")
	if _, err := os.Stat("/node"); err == nil {
		patch := fmt.Sprintf(`[
		 {"id":"agent-default-model","config":{"provider":"radyard","model":%q}},
		 {"id":"llm-pi-ai","config":{"providers":{"radyard":{"displayName":"Radyard","apiKeyEnv":"RADIANCE_LOCAL","api":"openai-completions","baseURL":"http://127.0.0.1:18255/v1","models":[{"id":%q,"name":%q,"contextWindow":8192}],"retryPolicy":{"mode":"normal","maxRetries":0}}}}}
		]`, model, model, model)
		must(os.WriteFile("/tmp/local.yml", []byte(patch), 0600))
		cmd = exec.Command("/node", "/node_modules/@deepseek-ai/dsh/lib/bin.js", "headless", "--patch", "/tmp/local.yml", "--approval-policy", "never", "-")
		cmd.Env = append(os.Environ(), "RADIANCE_LOCAL=local")
	}
	cmd.Stdin = os.Stdin
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	must(cmd.Run())
}

func endpoint(model, target string) http.HandlerFunc {
	client := http.Client{Transport: &http.Transport{Proxy: nil}, Timeout: 110 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	return func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "POST" || r.URL.RequestURI() != "/v1/chat/completions" {
			http.NotFound(w, r)
			return
		}
		var body map[string]json.RawMessage
		raw, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 2<<20))
		if err != nil || json.Unmarshal(raw, &body) != nil || body["messages"] == nil {
			http.Error(w, "invalid request", 400)
			return
		}
		var selected string
		if json.Unmarshal(body["model"], &selected) != nil || selected != model {
			http.Error(w, "unavailable model", 403)
			return
		}
		clean := map[string]json.RawMessage{}
		for _, k := range []string{"model", "messages", "stream", "tools", "tool_choice", "temperature", "top_p", "stream_options"} {
			if v, ok := body[k]; ok {
				clean[k] = v
			}
		}
		// Local tools are text-only. Reject external media references.
		var messages []struct {
			Content any `json:"content"`
		}
		if json.Unmarshal(body["messages"], &messages) != nil {
			http.Error(w, "invalid messages", 400)
			return
		}
		for _, m := range messages {
			switch c := m.Content.(type) {
			case nil, string:
			case []any:
				for _, part := range c {
					p, ok := part.(map[string]any)
					if !ok || p["type"] != "text" {
						http.Error(w, "text messages only", 400)
						return
					}
					if _, ok := p["text"].(string); !ok {
						http.Error(w, "text required", 400)
						return
					}
				}
			default:
				http.Error(w, "text messages only", 400)
				return
			}
		}
		clean["max_tokens"] = json.RawMessage("1024")
		payload, err := json.Marshal(clean)
		if err != nil {
			http.Error(w, "bad request", 400)
			return
		}
		req, err := http.NewRequestWithContext(r.Context(), "POST", target+"/v1/chat/completions", bytes.NewReader(payload))
		if err != nil {
			http.Error(w, "bad endpoint", 500)
			return
		}
		req.Header.Set("Content-Type", "application/json")
		if key := os.Getenv("RADYARD_HARNESS_KEY"); key != "" {
			req.Header.Set("Authorization", "Bearer "+key)
		}
		resp, err := client.Do(req)
		if err != nil {
			http.Error(w, "gateway unavailable", 502)
			return
		}
		defer resp.Body.Close()
		if resp.StatusCode != 200 {
			http.Error(w, "gateway rejected request", 502)
			return
		}
		w.Header().Set("Content-Type", resp.Header.Get("Content-Type"))
		io.Copy(w, io.LimitReader(resp.Body, 8<<20))
	}
}

func run() error {
	if len(os.Args) == 3 && os.Args[1] == "inside" {
		inside(os.Args[2])
		return nil
	}
	if len(os.Args) != 5 {
		return fmt.Errorf("expected workspace, model, binary, prompt")
	}
	root, model, binary, prompt := os.Args[1], os.Args[2], os.Args[3], os.Args[4]
	base := os.Getenv("RADYARD_WORKSPACES")
	target := os.Getenv("RADYARD_HARNESS_URL")
	if !regexp.MustCompile("^http://127[.]0[.]0[.]1:[0-9]{1,5}$").MatchString(target) || !regexp.MustCompile("^[a-zA-Z0-9_.-]{1,100}$").MatchString(model) {
		return fmt.Errorf("invalid endpoint or model")
	}
	real, err := filepath.EvalSymlinks(root)
	if err != nil || !filepath.IsAbs(base) || base == "/" || filepath.Dir(root) != base || real != root || filepath.Clean(root) != root {
		return fmt.Errorf("invalid workspace")
	}
	data, err := filepath.EvalSymlinks(os.Getenv("RADYARD_DATA_DIR"))
	if err != nil || !filepath.IsAbs(data) || strings.HasPrefix(root+"/", data+"/") || strings.HasPrefix(data+"/", root+"/") {
		return fmt.Errorf("workspace overlaps data")
	}
	if len(prompt) > 8192 || strings.TrimSpace(prompt) == "" {
		return fmt.Errorf("prompt required")
	}
	dir, err := os.MkdirTemp(data, ".run-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	socket := filepath.Join(dir, "model.sock")
	ln, err := net.Listen("unix", socket)
	if err != nil {
		return err
	}
	defer ln.Close()
	svc := server(endpoint(model, target))
	defer svc.Close()
	go svc.Serve(ln)
	self, err := os.Executable()
	if err != nil {
		return err
	}
	ctx, cancel := context.WithTimeout(context.Background(), 150*time.Second)
	defer cancel()
	args := []string{"--unshare-user", "--unshare-all", "--disable-userns", "--new-session", "--die-with-parent", "--clearenv", "--setenv", "HOME", "/tmp", "--setenv", "PATH", "/", "--ro-bind", self, "/bridge", "--ro-bind", socket, "/model.sock", "--dev", "/dev", "--proc", "/proc", "--tmpfs", "/tmp", "--bind", root, "/workspace", "--chdir", "/workspace"}
	if binary == "deepseek-harness" {
		dist := filepath.Join(data, "host/harnesses/deepseek-harness/dsh-v0.4.1-alpha.1")
		args = append(args, "--ro-bind", dist+"/node/bin/node", "/node", "--ro-bind", dist+"/node_modules", "/node_modules")
		for _, lib := range []string{"/lib64/ld-linux-x86-64.so.2", "libdl.so.2", "libstdc++.so.6", "libm.so.6", "libgcc_s.so.1", "libpthread.so.0", "libc.so.6"} {
			if !filepath.IsAbs(lib) {
				lib = "/usr/lib/x86_64-linux-gnu/" + lib
			}
			args = append(args, "--ro-bind", lib, lib)
		}
	} else {
		args = append(args, "--ro-bind", binary, "/upi")
	}
	args = append(args, "--", "/bridge", "inside", model)
	cmd := exec.CommandContext(ctx, "/usr/bin/bwrap", args...)
	cmd.Stdin = strings.NewReader(prompt + "\n")
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	cmd.Env = []string{"PATH=/usr/bin:/bin"}
	cmd.SysProcAttr = &syscall.SysProcAttr{Pdeathsig: syscall.SIGKILL}
	return cmd.Run()
}
func main() { must(run()) }
