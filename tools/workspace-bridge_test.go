package main

import (
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func TestModelScope(t *testing.T) {
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		data, _ := io.ReadAll(r.Body)
		if r.URL.Path != "/v1/chat/completions" || strings.Contains(string(data), "extra") || r.Header.Get("Authorization") != "Bearer fixture" {
			t.Error("unexpected forwarded request")
		}
		w.Write([]byte("ok"))
	}))
	defer upstream.Close()
	t.Setenv("RADYARD_HARNESS_KEY", "fixture")
	h := endpoint("test", upstream.URL)
	for _, c := range []struct {
		path, body string
		status     int
	}{
		{"/admin/reload", "{}", 404},
		{"/v1/chat/completions", "{\"model\":\"another\",\"messages\":[]}", 403},
		{"/v1/chat/completions", "{\"model\":\"test\",\"messages\":[{\"content\":[{\"type\":\"image_url\"}]}]}", 400},
		{"/v1/chat/completions", "{\"model\":\"test\",\"messages\":[],\"extra\":true}", 200},
	} {
		rr := httptest.NewRecorder()
		h.ServeHTTP(rr, httptest.NewRequest("POST", c.path, strings.NewReader(c.body)))
		if rr.Code != c.status {
			t.Fatal(rr.Code, c.status)
		}
	}
}

// Use an actual bwrap invocation and the pinned static CLI, with a loopback
// fixture in place of the inference server. The fixture cannot read the task.
func TestWorkspace(t *testing.T) {
	bin, upi := os.Getenv("RADYARD_WORKSPACE_BRIDGE"), os.Getenv("TEST_UPI")
	if bin == "" || upi == "" {
		t.Skip("Linux integration fixture not configured")
	}
	parent := t.TempDir()
	root := filepath.Join(parent, "project")
	must(os.Mkdir(root, 0700))
	must(os.WriteFile(filepath.Join(root, "sample.txt"), []byte("inside-ok"), 0600))
	must(os.WriteFile(filepath.Join(parent, "outside.txt"), []byte("outside-fixture"), 0600))
	must(os.Symlink("../outside.txt", filepath.Join(root, "other.txt")))
	must(os.Symlink(root, filepath.Join(parent, "alias")))
	t.Setenv("RADYARD_WORKSPACES", parent)
	step := 0
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		if strings.Contains(string(body), "outside-fixture") {
			t.Error("unexpected sibling file exposure")
		}
		if step > 0 && step <= 2 && !strings.Contains(string(body), "inside-ok") {
			t.Error("workspace read failed")
		}
		w.Header().Set("Content-Type", "text/event-stream")
		if step < 2 {
			name := []string{"sample.txt", "other.txt"}[step]
			io.WriteString(w, "data: {\"id\":\"x\",\"object\":\"chat.completion.chunk\",\"model\":\"test\",\"choices\":[{\"index\":0,\"delta\":{\"role\":\"assistant\",\"tool_calls\":[{\"index\":0,\"id\":\"call"+name+"\",\"type\":\"function\",\"function\":{\"name\":\"read\",\"arguments\":\"{\\\"path\\\":\\\""+name+"\\\"}\"}}]},\"finish_reason\":null}]}\n\ndata: {\"choices\":[{\"index\":0,\"delta\":{},\"finish_reason\":\"tool_calls\"}]}\n\n")
		} else {
			io.WriteString(w, "data: {\"id\":\"x\",\"model\":\"test\",\"choices\":[{\"index\":0,\"delta\":{\"role\":\"assistant\",\"content\":\"done-ok\"},\"finish_reason\":\"stop\"}]}\n\n")
		}
		step++
		io.WriteString(w, "data: [DONE]\n\n")
	}))
	defer upstream.Close()
	t.Setenv("RADYARD_HARNESS_URL", upstream.URL)
	for _, bad := range []string{parent, filepath.Join(parent, "alias")} {
		if exec.Command(bin, bad, "test", upi, "Read sample").Run() == nil {
			t.Fatal("accepted invalid workspace")
		}
	}
	out, err := exec.Command(bin, root, "test", upi, "read the sample").CombinedOutput()
	if err != nil || !strings.Contains(string(out), "done-ok") || step != 3 {
		t.Fatalf("step=%d %s %v", step, out, err)
	}
}

func TestDeepSeek(t *testing.T) {
	bin := os.Getenv("RADYARD_WORKSPACE_BRIDGE")
	if bin == "" || os.Getenv("TEST_DSH") != "1" {
		t.Skip("DeepSeek not configured")
	}
	parent := t.TempDir()
	root := filepath.Join(parent, "project")
	must(os.Mkdir(root, 0700))
	t.Setenv("RADYARD_WORKSPACES", parent)
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/event-stream")
		io.WriteString(w, `data: {"id":"abc","object":"chat.completion.chunk","model":"test","choices":[{"index":0,"delta":{"role":"assistant","content":"deepseek-ok"},"finish_reason":"stop"}]}

data: [DONE]

`)
	}))
	defer upstream.Close()
	t.Setenv("RADYARD_HARNESS_URL", upstream.URL)
	out, err := exec.Command(bin, root, "test", "deepseek-harness", "Say hello").CombinedOutput()
	if err != nil || !strings.Contains(string(out), "deepseek-ok") {
		t.Fatalf("%s %v", out, err)
	}
}
