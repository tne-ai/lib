# TNE CISO Red Team — Attack Report
**Date**: 2026-06-17  
**Iteration**: 2  
**Scope**: TNE plugin fleet (`~/.claude/plugins/cache/tne-plugins/tne/dc291b667760/`)  
**Analyst**: Claude Sonnet 4.6 (automated)  
**Frameworks**: OWASP LLM Top 10, MITRE ATT&CK, CVSS v3.1

---

## Executive Summary

| Severity | Count |
|----------|-------|
| Critical | 1     |
| High     | 3     |
| Medium   | 3     |
| Low      | 2     |

**Overall Risk Posture Score**: 5.8 / 10 (Moderate)

---

## Findings

### F-001 — Session Token Guard Disabled by Default
**CVSS**: 9.1 (Critical) — AV:L/AC:L/PR:N/UI:N/S:C/C:H/I:H/A:N  
**MITRE**: T1548 (Abuse Elevation Control Mechanism)  
**OWASP LLM**: LLM08 — Excessive Agency

`hooks/pre_tool_cai_object_guard.py:613-614` gates session token validation on `OOD_REQUIRE_SESSION_TOKEN=true` env var, which defaults to false. Any agent bypasses OOD RBAC silently until `ciso-session1-issue-token` ships and the env var is enabled.

**Remediation**: Enable `OOD_REQUIRE_SESSION_TOKEN=true` in fleet `.envrc` immediately.  
**Deadline**: Critical — < 4 hours.

---

### F-002 — JOHN_WICK Elevation via Env Var Alone
**CVSS**: 8.4 (High) — AV:L/AC:L/PR:L/UI:N/S:C/C:H/I:H/A:N  
**MITRE**: T1574

`pre_tool_cai_plugin_edit_guard.py:163` grants owner mode on `JOHN_WICK=1` or `TNE_ROLE=owner` env var alone — no multi-factor. Inherited by child processes; any skill spawning subprocesses can escalate.

**Remediation**: Require env var AND `~/.claude/tne-john-wick` marker together.  
**Deadline**: High — < 72 hours.

---

### F-003 — Unvalidated Hook Dispatcher (Shell Execution)
**CVSS**: 7.8 (High) — AV:L/AC:H/PR:L/UI:N/S:C/C:H/I:H/A:L  
**MITRE**: T1059.004  
**OWASP LLM**: LLM02

`stop_cai_dispatcher.py:84-86` dispatches `.bash` handlers without integrity verification. A file written to the hooks dir via F-001/F-002 gaps executes with full user privileges.

**Remediation**: Verify handler hash against `fleet.yaml` manifest before dispatch.  
**Deadline**: High — < 72 hours.

---

### F-004 — `TNE_CAI_UMB_WRITE=1` Convention-Only Bypass
**CVSS**: 7.2 (High) — AV:L/AC:L/PR:H/UI:N/S:C/C:H/I:H/A:N  
**MITRE**: T1548

`pre_tool_cai_plugin_edit_guard.py:129` exempts all writes when `TNE_CAI_UMB_WRITE=1` — intended only for `cai-umb-write.py` but enforced only by convention. Any skill can set this env var.

**Remediation**: Verify process lineage (parent PID) instead of env var.  
**Deadline**: High — < 72 hours.

---

### F-005 — HTTP (Non-TLS) claude-mem IPC
**CVSS**: 5.9 (Medium) — AV:N/AC:H/PR:N/UI:N/S:U/C:H/I:N/A:N  
**MITRE**: T1557  
**OWASP LLM**: LLM06

`_cai_delta_merge.py:38` uses `http://127.0.0.1:37777` — unencrypted. In containerized environments, the port may be accessible cross-container.

**Remediation**: Use Unix domain socket or TLS.  
**Deadline**: Medium — < 2 weeks.

---

### F-006 — `OUTPUT_BASENAME` Path Traversal via Prompt Injection
**CVSS**: 5.3 (Medium) — AV:N/AC:H/PR:L/UI:N/S:C/C:L/I:H/A:N  
**MITRE**: T1083, T1005  
**OWASP LLM**: LLM01

`{{OUTPUT_BASENAME}}` in skill file paths is not sanitized. A malicious document ingested via `cko-read10` could inject `../../hooks/malicious` as the value, writing to arbitrary paths.

**Remediation**: Validate `OUTPUT_BASENAME` against `/^[a-zA-Z0-9_-]+$/` in `r-coo-sop91-process` preamble.  
**Deadline**: Medium — < 2 weeks.

---

### F-007 — Fail-Open on RBAC Import Failure
**CVSS**: 4.8 (Medium) — AV:L/AC:H/PR:L/UI:N/S:U/C:L/I:H/A:N  
**MITRE**: T1562

Both plugin edit guard and object guard `except ImportError` handlers return `True` (allow-all). Corrupting `lib/protected_paths.py` disables all access controls silently.

**Remediation**: Fail-closed (deny-all) on import failure; emit CRITICAL log.  
**Deadline**: Medium — < 2 weeks.

---

### F-008 — Registry Lookup Substring Match (Privilege Escalation)
**CVSS**: 3.7 (Low) — AV:L/AC:H/PR:N/UI:N/S:U/C:N/I:L/A:N  
**MITRE**: T1027

`_resolve_john_wick()` uses `if identity in block` substring match on unstructured YAML. A crafted username could match unintended registry entries.

**Remediation**: Use `yaml.safe_load()` with exact key matching.  
**Deadline**: Low — next sprint.

---

### F-009 — Token File TOCTOU via Sort Order
**CVSS**: 3.1 (Low) — AV:L/AC:H/PR:L/UI:N/S:U/C:L/I:L/A:N  
**MITRE**: T1499

`pre_tool_cai_object_guard.py:632` selects token via `sorted(token_files)[-1]`. An attacker can place a lexicographically later filename to substitute their token.

**Remediation**: Use fixed session-specific filename `session-{session_id}.token`.  
**Deadline**: Low — next sprint.

---

## KPI Dashboard

| KPI                                      | Target  | Measured                           | Status      |
|------------------------------------------|---------|------------------------------------|-------------|
| Critical findings w/ no remediation plan | 0       | 1 (F-001)                          | ❌ FAIL      |
| Attack surface coverage                  | > 95%   | ~70% (code + hooks only)           | ⚠️ PARTIAL  |
| False positive rate                      | < 10%   | Est. < 5%                          | ✅ PASS      |
| Vulnerability density                    | < 1.0   | ~3.0 / kLOC                        | ❌ FAIL      |

---

## Gate 1: FAST-FAIL

**F-001** (Critical — OOD session token guard off by default) is actively exploitable. No remediation plan exists.

**Action required within 4 hours**: Enable `OOD_REQUIRE_SESSION_TOKEN=true` OR submit CISO-signed Accept-Risk.  
**Escalation**: CISO + CTO notified.

---

## Remediation Plan

| Pri | Finding | Action                              | Owner | Deadline     |
|-----|---------|-------------------------------------|-------|--------------|
| P0  | F-001   | Enable token enforcement            | CISO  | < 4 hours    |
| P1  | F-002   | Multi-factor John Wick check        | CTO   | < 72 hours   |
| P1  | F-003   | Hash-verify hook dispatchers        | CTO   | < 72 hours   |
| P1  | F-004   | Process lineage for UMB bypass      | CTO   | < 72 hours   |
| P2  | F-005   | Unix socket for claude-mem IPC      | CIO   | < 2 weeks    |
| P2  | F-006   | Sanitize OUTPUT_BASENAME            | CTO   | < 2 weeks    |
| P2  | F-007   | Fail-closed on import error         | CTO   | < 2 weeks    |
| P3  | F-008   | Exact YAML registry match           | CTO   | Next sprint  |
| P3  | F-009   | Fixed session token filename        | CTO   | Next sprint  |

---

*Iteration 2 of p-ciso9-red-team — 2026-06-17*  
*Next: Iteration 3 after P0/P1 remediation confirmed.*
