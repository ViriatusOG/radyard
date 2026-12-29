# `radyard.auth.api.v1`

Version 1 public contract for local authentication, authorization, sessions, and audit records.
Web and app code depend on this package only; they do not import runtime, fake, migration, or FFI internals.

## Services and signatures

```blood
pub service AuthService {
    fn status() -> OperationStatus
    fn persistence() -> PersistenceStatus
    fn setup_status() -> SetupState
    fn begin_setup() -> SetupResult fails { AuthError }
    fn complete_setup(request: SetupCompletion) -> LoginResult fails { AuthError }
    fn login(username: str, password: str) -> LoginResult fails { AuthError }
    fn logout(session_token: str) fails { AuthError }
    fn create_user(actor_token: str, request: CreateUserRequest) -> User fails { AuthError }
    fn list_users(actor_token: str) -> Vec<User> fails { AuthError }
    fn set_user_role(actor_token: str, user_id: u64, role: Role) -> User fails { AuthError }
    fn set_user_active(actor_token: str, user_id: u64, active: bool) -> User fails { AuthError }
    fn grant_permission(actor_token: str, user_id: u64, permission: Permission, model: Option<str>) -> PermissionGrant fails { AuthError }
    fn revoke_permission(actor_token: str, grant_id: u64) fails { AuthError }
    fn list_permissions(actor_token: str, user_id: u64) -> Vec<PermissionGrant> fails { AuthError }
}

pub service SessionService {
    fn resolve(session_token: str) -> SessionInfo fails { AuthError }
    fn revoke(session_token: str) fails { AuthError }
    fn verify_csrf(session_token: str, csrf_token: str) -> bool
}

pub service PermissionService {
    fn authorize(session_token: str, permission: Permission, model: Option<str>) -> Authorization
    fn effective(session_token: str, model: Option<str>) -> Vec<Permission> fails { AuthError }
}

pub service AuditService {
    fn record(actor_token: Option<str>, action: str, detail: str) fails { AuthError }
    fn list(actor_token: str, limit: u64) -> Vec<AuditEntry> fails { AuthError }
}

pub service PasswordService {
    fn hash(password: str, salt: str) -> str fails { AuthError }
    fn verify(encoded: str, password: str) -> bool fails { AuthError }
}
```

DTOs and their fields are defined in `src/auth_api.blood`. `User` never contains a password hash;
`LoginResult` returns raw session and CSRF tokens once. `PermissionGrant.model == None` means a global
grant, while `Some(name)` is an exact model scope. `AuthorizationReason` explains every denial.

## Authorization policy

- Roles are `admin`, `operator`, `user`, and `viewer`; `role_permissions` defines their allowlists.
- Individual grants are unioned with role permissions. There is no implicit allow rule.
- A model-scoped grant authorizes only an exact matching model request. It does not authorize a
  different model or a request without a model.
- Missing, expired, revoked, and inactive-user sessions are denied. `authorize` returns a reasoned
  denial instead of hiding the failure; fallible APIs return `AuthError`.
- Account administration requires `ManageUsers`, `ManageRoles`, or `ManagePermissions` as appropriate.
  Audit listing requires `ReadAudit`.

## Persistence and compatibility

`AuthService.persistence()` returns `PersistenceStatus.Unsupported` for the current runtime. Its
state is volatile and must not be described as durable or SQLite-backed. The SQL migration is an
auth-owned schema definition for a future persistent adapter, not an applied migration. API version
`v1` and migration version `0001` are independent.
