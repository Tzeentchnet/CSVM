import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { isToolCallEventType } from "@earendil-works/pi-coding-agent";
import { exec, execFile } from "child_process";
import { promisify } from "util";

const pExec = promisify(exec);
const pExecFile = promisify(execFile);

const IS_WINDOWS = process.platform === "win32";

interface HookResult {
  blocked: boolean;
  message: string;
  reason: string;
}

const NOT_BLOCKED: HookResult = { blocked: false, message: "", reason: "" };

// A gate script under scripts/, run with the command as -Command. Exit 2 blocks.
interface Gate {
  script: string;
  reason: string;
  fallback: string;
  timeout: number;
  level: "error" | "info";
  bashOnly?: boolean;
  windowsOnly?: boolean;
}

const GATES: Gate[] = [
  // Whether a command invokes the Godot binary is CheckGodotCommand.ps1's decision.
  {
    script: "CheckGodotCommand.ps1",
    reason: "direct Godot launch",
    fallback: "Launch scripted Godot runs through scripts/RunProbe.ps1",
    timeout: 15000,
    level: "error",
  },
  // Whether a command runs sed in place on Windows is CheckShellEdit.ps1's decision.
  {
    script: "CheckShellEdit.ps1",
    reason: "sed -i rewrites CRLF files LF on Windows",
    fallback: "Edit the file with the edit tool instead of sed -i",
    timeout: 15000,
    level: "error",
  },
  // Commit content checks (encoding, item IDs, golden prose, comment caps, doc entries), written
  // once in CheckCommitContent.ps1 for every harness. The gate decides what is a commit.
  {
    script: "CheckCommitContent.ps1",
    reason: "commit content checks failed",
    fallback: "Commit content checks failed",
    timeout: 300000,
    level: "error",
  },
];

export default function (pi: ExtensionAPI) {
  let warnedNoPwsh = false;

  pi.on("tool_call", async (event, ctx) => {
    const isBash = isToolCallEventType("bash", event);
    const isPs = isToolCallEventType("powershell", event);
    if (!isBash && !isPs) return;

    const command: string | undefined = (event as any).input?.command;
    if (!command) return;

    // 1. Shell syntax check: pure string matching, no PowerShell needed.
    const syntax = checkShellSyntax(isBash ? "Bash" : "PowerShell", command);
    if (syntax.blocked) {
      ctx.ui.notify(syntax.message, "error");
      return { block: true, reason: syntax.reason };
    }

    // 2-3. Script gates.
    const root = await getGitRoot(ctx.cwd);
    if (!root) return;
    const shell = await findPowerShell();
    if (!shell) {
      if (!warnedNoPwsh) {
        warnedNoPwsh = true;
        ctx.ui.notify("hooks: no pwsh/powershell on PATH - script gates (Godot, commit content) are skipped", "warning");
      }
      return;
    }

    for (const gate of GATES) {
      if (gate.bashOnly && !isBash) continue;
      if (gate.windowsOnly && !IS_WINDOWS) continue;
      const result = await runGate(shell, ctx.cwd, `${root}/scripts/${gate.script}`, command, gate);
      if (result.blocked) {
        ctx.ui.notify(result.message, gate.level);
        return { block: true, reason: result.reason };
      }
    }
  });
}

function checkShellSyntax(tool: "Bash" | "PowerShell", c: string): HookResult {
  if (tool === "Bash" && /@'\r?\n/.test(c) && /(^|\n)'@/.test(c)) {
    return {
      blocked: true,
      message:
        "BLOCKED: PowerShell here-string (@' ... '@) in the Bash tool, which takes a heredoc. Bash treats the @ lines as literal text instead of failing, so the content lands corrupted (this has silently mangled commit messages). Use a heredoc: cmd <<'EOF' ... EOF. For a multi-line commit message prefer Write to a file, then: git commit -F <file>.",
      reason: "shell syntax error",
    };
  }
  if (tool === "PowerShell" && (/<<-?\s*'?[A-Za-z_]/.test(c) || c.includes("/dev/null"))) {
    return {
      blocked: true,
      message:
        "BLOCKED: bash syntax (heredoc or /dev/null) in the PowerShell tool. Use a here-string @' ... '@ with the closing delimiter at column 0, and $null instead of /dev/null.",
      reason: "shell syntax error",
    };
  }
  return NOT_BLOCKED;
}

async function runGate(shell: string, cwd: string, script: string, command: string, gate: Gate): Promise<HookResult> {
  try {
    // execFile with an argument vector: nothing in the command needs quoting. The gates take
    // -Command rather than stdin, since promisify(execFile) cannot write to a child's stdin.
    await pExecFile(shell, ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-Command", command], {
      cwd,
      timeout: gate.timeout,
    });
  } catch (error: any) {
    if (error.code === 2) {
      return { blocked: true, message: error.stderr || error.message || gate.fallback, reason: gate.reason };
    }
  }
  return NOT_BLOCKED;
}

let shellCache: string | null | undefined;

// Windows PowerShell on Windows; PowerShell 7 (pwsh) elsewhere, or null when neither exists.
async function findPowerShell(): Promise<string | null> {
  if (shellCache !== undefined) return shellCache;
  const candidates = IS_WINDOWS ? ["powershell", "pwsh"] : ["pwsh"];
  for (const candidate of candidates) {
    try {
      await pExecFile(candidate, ["-NoProfile", "-Command", "exit 0"], { timeout: 15000 });
      return (shellCache = candidate);
    } catch {
      // try the next one
    }
  }
  return (shellCache = null);
}

async function getGitRoot(cwd: string): Promise<string | null> {
  try {
    // No shell override: on Windows, spawning "/bin/bash" fails ENOENT and would silently
    // disable every gate built on this helper.
    const { stdout } = await pExec("git rev-parse --show-toplevel", { cwd });
    return stdout.trim();
  } catch {
    return null;
  }
}
