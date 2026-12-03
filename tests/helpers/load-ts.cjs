// Carrega módulos TypeScript do projeto (com o alias "@/") direto no Node, sem build. Usa o "typescript" do próprio projeto.
const Module = require("node:module");
const fs = require("node:fs");
const path = require("node:path");
const ts = require("typescript");

const root = path.resolve(__dirname, "../..");
const origResolve = Module._resolveFilename;
Module._resolveFilename = function (request, parent, ...rest) {
  if (request.startsWith("@/")) {
    const base = path.join(root, "src", request.slice(2));
    for (const ext of ["", ".ts", ".tsx", "/index.ts"]) {
      const f = base + ext;
      if (fs.existsSync(f) && fs.statSync(f).isFile()) return f;
    }
  }
  return origResolve.call(this, request, parent, ...rest);
};
Module._extensions[".ts"] = function (module, filename) {
  const out = ts.transpileModule(fs.readFileSync(filename, "utf8"), {
    fileName: filename,
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022, esModuleInterop: true },
  }).outputText;
  module._compile(out, filename);
};

module.exports = { load: (rel) => require(path.join(root, rel)), root };
