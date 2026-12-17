// Checks that Luau files compile, using Roblox Studio's compiler (nothing in the place is changed).
// Usage: node tools/check-lua.js <file.lua> [more files...]
// Needs Studio open with its MCP server enabled; uses tools/studio-mcp.js.

const fs = require("fs");
const path = require("path");
const os = require("os");
const { spawnSync } = require("child_process");

function longString(s) {
	let n = 0;
	while (s.includes("]" + "=".repeat(n) + "]")) n++;
	const eq = "=".repeat(n);
	return "[" + eq + "[\n" + s + "]" + eq + "]";
}

let lua = "local out = {}\n";
for (const f of process.argv.slice(2)) {
	const src = fs.readFileSync(f, "utf8").replace(/^\uFEFF/, "");
	const name = path.basename(f);
	lua += `do\n\tlocal fn, err = loadstring(${longString(src)}, "=${name}")\n`;
	lua += `\ttable.insert(out, (fn and "OK   " or "FAIL ") .. "${name}" .. (err and ("\\n   " .. tostring(err)) or ""))\nend\n`;
}
lua += `return table.concat(out, "\\n")\n`;

const tmp = path.join(os.tmpdir(), `check-${process.pid}.lua`);
fs.writeFileSync(tmp, lua, "utf8");
const r = spawnSync(process.execPath, [path.join(__dirname, "studio-mcp.js"), "luau", tmp, "Edit"], {
	encoding: "utf8",
	maxBuffer: 64 * 1024 * 1024,
});
fs.unlinkSync(tmp);
process.stdout.write(r.stdout || "");
process.stderr.write(r.stderr || "");
process.exit(r.status === null ? 1 : r.status);
