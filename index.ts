#!/usr/bin/env node
import { Server } from "@modelcontextprotocol/sdk/server/index.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import {
  CallToolRequestSchema,
  ListToolsRequestSchema,
  type Tool,
} from "@modelcontextprotocol/sdk/types.js";
import { exec } from "child_process";
import { promisify } from "util";
import path from "path";
import { fileURLToPath } from "url";
import fs from "fs";

const execAsync = promisify(exec);

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Resolve scripts directory (works both in dev and dist)
function getScriptsDir(): string {
  const distScripts = path.join(__dirname, "..", "scripts");
  const devScripts = path.join(__dirname, "scripts");
  if (fs.existsSync(distScripts)) return distScripts;
  return devScripts;
}

// Define the Claude Desktop tool
const CLAUDE_TOOL: Tool = {
  name: "claude_desktop",
  description:
    "Interact with the Claude desktop app on Windows. Send prompts and get responses from Claude AI.",
  inputSchema: {
    type: "object",
    properties: {
      operation: {
        type: "string",
        description: "Operation to perform: 'ask' or 'get_conversations'",
        enum: ["ask", "get_conversations"],
      },
      prompt: {
        type: "string",
        description:
          "The prompt to send to Claude (required for ask operation)",
      },
    },
    required: ["operation"],
  },
};

const server = new Server(
  {
    name: "Claude Desktop MCP Tool (Windows)",
    version: "1.0.0",
  },
  {
    capabilities: {
      tools: {},
    },
  },
);

/**
 * Run a PowerShell script file with optional arguments.
 * Uses -ExecutionPolicy Bypass so user doesn't need to change system policy.
 */
async function runPowerShell(
  scriptName: string,
  args: Record<string, string> = {},
): Promise<string> {
  const scriptPath = path.join(getScriptsDir(), scriptName);

  // Build argument string
  const argParts = Object.entries(args).map(
    ([key, value]) =>
      `-${key} "${value.replace(/"/g, '`"').replace(/\$/g, '`$')}"`,
  );

  const command = `powershell.exe -NoProfile -ExecutionPolicy Bypass -File "${scriptPath}" ${argParts.join(" ")}`;

  try {
    const { stdout, stderr } = await execAsync(command, {
      maxBuffer: 10 * 1024 * 1024, // 10 MB
      timeout: 300_000, // 5 minutes (Claude can take longer)
      windowsHide: true,
    });

    if (stderr && !stdout) {
      throw new Error(stderr.trim());
    }

    return stdout.trim();
  } catch (error: any) {
    if (error.stdout?.trim()) return error.stdout.trim();
    throw new Error(
      `PowerShell execution failed: ${error.message ?? String(error)}`,
    );
  }
}

// Check if Claude app is installed and running
async function checkClaudeAccess(): Promise<boolean> {
  try {
    const result = await runPowerShell("check-claude.ps1");
    if (result.includes("ERROR:")) {
      throw new Error(result.replace("ERROR:", "").trim());
    }
    return true;
  } catch (error) {
    console.error("Claude access check failed:", error);
    throw new Error(
      `Cannot access Claude app. Please make sure Claude Desktop is installed. Error: ${error instanceof Error ? error.message : String(error)}`,
    );
  }
}

// Function to send a prompt to Claude
async function askClaude(prompt: string): Promise<string> {
  await checkClaudeAccess();

  try {
    // Base64-encode the prompt to safely pass Unicode
    const encodedPrompt = Buffer.from(prompt, "utf-8").toString("base64");

    const args: Record<string, string> = {
      EncodedPrompt: encodedPrompt,
    };

    const result = await runPowerShell("ask-claude.ps1", args);

    if (result.includes("ERROR:")) {
      throw new Error(result.replace("ERROR:", "").trim());
    }

    // Post-process the result
    let cleanedResult = result
      .replace(/Copy$/gm, "")
      .replace(/Retry$/gm, "")
      .replace(/▍/g, "")
      .replace(/Claude can make mistakes.*$/gm, "")
      .trim();

    const isLikelyComplete =
      cleanedResult.length > 50 ||
      cleanedResult.endsWith(".") ||
      cleanedResult.endsWith("!") ||
      cleanedResult.endsWith("?") ||
      cleanedResult.endsWith(":") ||
      cleanedResult.endsWith(")") ||
      cleanedResult.endsWith("}") ||
      cleanedResult.endsWith("]") ||
      cleanedResult.includes("\n\n") ||
      /^[A-Z].*[.!?]$/.test(cleanedResult);

    if (cleanedResult.length > 0 && !isLikelyComplete) {
      console.warn("Warning: Claude response may be incomplete");
    }

    return cleanedResult;
  } catch (error) {
    console.error("Error interacting with Claude:", error);
    throw new Error(
      `Failed to get response from Claude: ${error instanceof Error ? error.message : String(error)}`,
    );
  }
}

// Function to get available conversations
async function getConversations(): Promise<string[]> {
  try {
    const result = await runPowerShell("get-conversations-claude.ps1");

    if (result.includes("ERROR:")) {
      throw new Error(result.replace("ERROR:", "").trim());
    }

    if (
      result === "No conversations found" ||
      result === "" ||
      result === "Claude is not running"
    ) {
      return [];
    }

    return result.split("\n").filter((line) => line.trim() !== "");
  } catch (error) {
    console.error("Error getting Claude conversations:", error);
    throw new Error(
      "Error retrieving conversations: " +
        (error instanceof Error ? error.message : String(error)),
    );
  }
}

function isClaudeArgs(args: unknown): args is {
  operation: "ask" | "get_conversations";
  prompt?: string;
} {
  if (typeof args !== "object" || args === null) return false;

  const { operation, prompt } = args as any;

  if (!operation || !["ask", "get_conversations"].includes(operation)) {
    return false;
  }

  if (operation === "ask" && !prompt) return false;
  if (prompt && typeof prompt !== "string") return false;

  return true;
}

server.setRequestHandler(ListToolsRequestSchema, async () => ({
  tools: [CLAUDE_TOOL],
}));

server.setRequestHandler(CallToolRequestSchema, async (request) => {
  try {
    const { name, arguments: args } = request.params;

    if (!args) {
      throw new Error("No arguments provided");
    }

    if (name === "claude_desktop") {
      if (!isClaudeArgs(args)) {
        throw new Error("Invalid arguments for Claude Desktop tool");
      }

      switch (args.operation) {
        case "ask": {
          if (!args.prompt) {
            throw new Error("Prompt is required for ask operation");
          }

          const response = await askClaude(args.prompt);

          return {
            content: [
              {
                type: "text",
                text: response || "No response received from Claude.",
              },
            ],
            isError: false,
          };
        }

        case "get_conversations": {
          const conversations = await getConversations();

          return {
            content: [
              {
                type: "text",
                text:
                  conversations.length > 0
                    ? `Found ${conversations.length} conversation(s):\n\n${conversations.join("\n")}`
                    : "No conversations found in Claude.",
              },
            ],
            isError: false,
          };
        }

        default:
          throw new Error(`Unknown operation: ${(args as any).operation}`);
      }
    }

    return {
      content: [{ type: "text", text: `Unknown tool: ${name}` }],
      isError: true,
    };
  } catch (error) {
    return {
      content: [
        {
          type: "text",
          text: `Error: ${error instanceof Error ? error.message : String(error)}`,
        },
      ],
      isError: true,
    };
  }
});

const transport = new StdioServerTransport();

await server.connect(transport);
console.error("Claude Desktop MCP Server (Windows) running on stdio");
