// Copies src/ files into the place open in Roblox Studio (Edit mode), like a one-shot Rojo sync.
// Usage: node tools/push.js [file ...]   (no arguments = every file under src/)
// Needs Studio open with its MCP server enabled; uses tools/studio-mcp.js.

const fs = require("fs");
const path = require("path");
const os = require("os");
const { spawnSync } = require("child_process");

const root = path.join(__dirname, "..");
const MAP = [
	{ dir: "src/shared", parent: 'game:GetService("ReplicatedStorage")', folder: "Shared" },
	{ dir: "src/server", parent: 'game:GetService("ServerScriptService")', folder: "Server" },
	{ dir: "src/client", parent: 'game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")', folder: "Client" },
];

function walk(dir) {
	const out = [];
	for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
		const p = path.join(dir, e.name);
		if (e.isDirectory()) out.push(...walk(p));
		else if (e.name.endsWith(".lua") || e.name.endsWith(".luau")) out.push(p);
	}
	return out;
}

function target(file) {
	const rel = path.relative(root, path.resolve(file)).replace(/\\/g, "/");
	for (const m of MAP) {
		if (!rel.startsWith(m.dir + "/")) continue;
		const parts = rel.slice(m.dir.length + 1).split("/");
		const file = parts.pop();
		let cls = "ModuleScript";
		let name = file.replace(/\.luau?$/, "");
		if (name.endsWith(".server")) {
			cls = "Script";
			name = name.slice(0, -7);
		} else if (name.endsWith(".client")) {
			cls = "LocalScript";
			name = name.slice(0, -7);
		}
		return { m, folders: parts, name, cls, rel };
	}
	throw new Error("not under a synced folder: " + rel);
}

function longString(s) {
	let n = 0;
	while (s.includes("]" + "=".repeat(n) + "]")) n++;
	const eq = "=".repeat(n);
	return "[" + eq + "[\n" + s + "]" + eq + "]";
}

const files = process.argv.length > 2 ? process.argv.slice(2) : walk(path.join(root, "src"));
let lua = `local out = {}
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local function put(parent, name, cls, src)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= cls then
		s:Destroy()
		s = nil
	end
	local created = false
	if not s then
		s = Instance.new(cls)
		s.Name = name
		s.Parent = parent
		created = true
	end
	if created or s.Source ~= src then
		s.Source = src
		table.insert(out, (created and "created " or "updated ") .. s:GetFullName())
	else
		table.insert(out, "same    " .. s:GetFullName())
	end
end
`;
for (const f of files) {
	const t = target(f);
	const src = fs.readFileSync(f, "utf8").replace(/^\uFEFF/, "");
	lua += `do\n\tlocal p = folder(${t.m.parent}, "${t.m.folder}")\n`;
	for (const sub of t.folders) lua += `\tp = folder(p, "${sub}")\n`;
	lua += `\tput(p, "${t.name}", "${t.cls}", ${longString(src)})\nend\n`;
}
lua += `return table.concat(out, "\\n")\n`;

const tmp = path.join(os.tmpdir(), `push-${process.pid}.lua`);
fs.writeFileSync(tmp, lua, "utf8");
const r = spawnSync(process.execPath, [path.join(__dirname, "studio-mcp.js"), "luau", tmp, "Edit"], {
	encoding: "utf8",
	maxBuffer: 64 * 1024 * 1024,
});
fs.unlinkSync(tmp);
process.stdout.write(r.stdout || "");
process.stderr.write(r.stderr || "");
process.exit(r.status === null ? 1 : r.status);
