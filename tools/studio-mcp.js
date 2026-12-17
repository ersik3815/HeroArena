// Bridge to Roblox Studio's built-in MCP server (stdio, JSON-RPC).
// Usage:
//   node studio-mcp.js list [--full]                       - list tools
//   node studio-mcp.js call <tool> [args.json]             - call a tool (arguments from a JSON file)
//   node studio-mcp.js luau <code.lua> [Edit|Server|Client] - run Luau in Studio
// studio_id is filled in automatically (first connected Studio) when missing.
// Images in results are saved to MCP_OUT_DIR (default ./mcp-out).

const { spawn } = require("child_process");
const fs = require("fs");
const path = require("path");

const OUT_DIR = process.env.MCP_OUT_DIR || path.join(__dirname, "mcp-out");
const TIMEOUT_MS = Number(process.env.MCP_TIMEOUT_MS || 600000);

function readText(file) {
	return fs.readFileSync(file, "utf8").replace(/^﻿/, "");
}

function start() {
	const proc = spawn("cmd.exe", ["/c", "cd /d %LOCALAPPDATA%\\Roblox && .\\mcp.bat"], {
		stdio: ["pipe", "pipe", "pipe"],
		windowsHide: true,
	});
	let buf = "";
	let stderr = "";
	const pending = new Map();
	let nextId = 1;

	proc.stderr.on("data", (d) => (stderr += d.toString()));
	proc.stdout.on("data", (d) => {
		buf += d.toString();
		let idx;
		while ((idx = buf.indexOf("\n")) >= 0) {
			const line = buf.slice(0, idx).trim();
			buf = buf.slice(idx + 1);
			if (!line) continue;
			let msg;
			try {
				msg = JSON.parse(line);
			} catch {
				continue;
			}
			if (msg.method && msg.id !== undefined) {
				// request from the server to the client
				const result = msg.method === "roots/list" ? { roots: [] } : undefined;
				const reply = result
					? { jsonrpc: "2.0", id: msg.id, result }
					: { jsonrpc: "2.0", id: msg.id, error: { code: -32601, message: "not supported" } };
				proc.stdin.write(JSON.stringify(reply) + "\n");
				continue;
			}
			if (msg.id !== undefined && pending.has(msg.id)) {
				const { resolve } = pending.get(msg.id);
				pending.delete(msg.id);
				resolve(msg);
			}
		}
	});

	function request(method, params) {
		const id = nextId++;
		return new Promise((resolve, reject) => {
			const timer = setTimeout(() => {
				pending.delete(id);
				reject(new Error(`timeout waiting for ${method}\n${stderr}`));
			}, TIMEOUT_MS);
			pending.set(id, {
				resolve: (m) => {
					clearTimeout(timer);
					resolve(m);
				},
			});
			proc.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n");
		});
	}
	function notify(method, params) {
		proc.stdin.write(JSON.stringify({ jsonrpc: "2.0", method, params }) + "\n");
	}
	return { proc, request, notify, getStderr: () => stderr };
}

function printResult(res) {
	if (res.error) {
		console.log("ERROR:", JSON.stringify(res.error, null, 2));
		return;
	}
	const r = res.result || {};
	if (r.isError) console.log("TOOL ERROR:");
	for (const item of r.content || []) {
		if (item.type === "text") {
			console.log(item.text);
		} else if (item.type === "image") {
			fs.mkdirSync(OUT_DIR, { recursive: true });
			const ext = (item.mimeType || "image/png").split("/")[1] || "png";
			const file = path.join(OUT_DIR, `shot-${Date.now()}-${Math.floor(Math.random() * 1000)}.${ext}`);
			fs.writeFileSync(file, Buffer.from(item.data, "base64"));
			console.log("IMAGE SAVED:", file);
		} else {
			console.log(JSON.stringify(item, null, 2));
		}
	}
	if (r.structuredContent && !(r.content || []).length) console.log(JSON.stringify(r.structuredContent, null, 2));
}

async function main() {
	const [cmd, a1, a2] = process.argv.slice(2);
	const c = start();
	try {
		const init = await c.request("initialize", {
			protocolVersion: "2025-06-18",
			capabilities: {},
			clientInfo: { name: "heroarena-bridge", version: "1.0" },
		});
		if (init.error) throw new Error("initialize failed: " + JSON.stringify(init.error));
		c.notify("notifications/initialized", {});

		if (cmd === "list") {
			const res = await c.request("tools/list", {});
			const tools = (res.result && res.result.tools) || [];
			if (a1 === "--full") {
				console.log(JSON.stringify(tools, null, 2));
			} else if (a1) {
				const t = tools.find((x) => x.name === a1);
				console.log(JSON.stringify(t, null, 2));
			} else {
				for (const t of tools) {
					const props = Object.keys((t.inputSchema && t.inputSchema.properties) || {});
					console.log(`- ${t.name}(${props.join(", ")})`);
				}
			}
			return;
		}

		let toolName, args;
		if (cmd === "call") {
			toolName = a1;
			args = a2 ? JSON.parse(readText(a2)) : {};
		} else if (cmd === "luau") {
			toolName = "execute_luau";
			args = { code: readText(a1), datamodel_type: a2 || "Edit" };
			if (process.env.MCP_LUAU_TIMEOUT) args.timeout = Number(process.env.MCP_LUAU_TIMEOUT);
		} else {
			console.log("usage: list [tool|--full] | call <tool> [args.json] | luau <file.lua> [Edit|Server|Client]");
			return;
		}

		// Studio attaches to the server a moment after it starts: wait up to ~15 s
		let studiosText = "";
		for (let attempt = 0; attempt < 30; attempt++) {
			const s = await c.request("tools/call", { name: "list_roblox_studios", arguments: {} });
			studiosText = ((s.result && s.result.content) || []).map((i) => i.text || "").join("\n");
			if (!/"studios"\s*:\s*\[\s*\]/.test(studiosText)) break;
			await new Promise((r) => setTimeout(r, 500));
		}
		if (toolName === "list_roblox_studios") {
			console.log(studiosText);
			return;
		}
		if (!args.studio_id) {
			let id = null;
			try {
				const parsed = JSON.parse(studiosText);
				const first = (parsed.studios || [])[0];
				if (first) id = first.id || first.studio_id || first.studioId;
			} catch {}
			if (id) args.studio_id = id;
			else console.log("(no studio_id found, list_roblox_studios said:)\n" + studiosText);
		}

		const res = await c.request("tools/call", { name: toolName, arguments: args });
		printResult(res);
	} catch (e) {
		console.log("BRIDGE ERROR:", e.message);
		const err = c.getStderr();
		if (err) console.log("STDERR:", err.slice(-2000));
		process.exitCode = 1;
	} finally {
		c.proc.stdin.end();
		setTimeout(() => {
			try {
				c.proc.kill();
			} catch {}
			process.exit();
		}, 200);
	}
}

main();
