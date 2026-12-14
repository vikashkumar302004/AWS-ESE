const fs = require("node:fs");
const path = require("node:path");
const esbuild = require("esbuild");

async function build() {
  const source = path.resolve("website");
  const output = path.resolve("dist");
  const html = fs.readFileSync(path.join(source, "index.html"), "utf8");
  const css = fs.readFileSync(path.join(source, "style.css"), "utf8");
  for (const match of (html + css).matchAll(/assets\/[\w./-]+/g)) {
    if (!fs.existsSync(path.join(source, match[0]))) {
      throw new Error("Missing asset " + match[0]);
    }
  }
  fs.mkdirSync(output, { recursive: true });
  fs.cpSync(path.join(source, "assets"), path.join(output, "assets"), { recursive: true });
  for (const file of ["style.css", "script.js"]) {
    const input = fs.readFileSync(path.join(source, file), "utf8");
    const result = await esbuild.transform(input, {
      loader: path.extname(file).slice(1),
      minify: true,
      target: "es2020"
    });
    fs.writeFileSync(path.join(output, file), result.code);
  }
  const revision = process.env.REVISION || "local";
  if (!/^(local|[0-9a-f]{40})$/.test(revision)) throw new Error("Invalid revision");
  if (!html.includes("</head>")) throw new Error("Missing head");
  const page = html.replace("</head>", '<meta name="revision" content="' + revision + '"></head>');
  fs.writeFileSync(path.join(output, "index.html"), page);
}

build().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
