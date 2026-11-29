const ROOT = `${import.meta.dir}/../game/build/web`;
const PORT = Number(process.env.MOBILE_WEB_PORT ?? 8796);
const PREFIX = process.env.MOBILE_WEB_PREFIX ?? "/acceptance/";

Bun.serve({
  hostname: "0.0.0.0",
  port: PORT,
  async fetch(request) {
    const pathname = decodeURIComponent(new URL(request.url).pathname);
    const relative = pathname.startsWith(PREFIX)
      ? pathname.slice(PREFIX.length)
      : pathname.replace(/^\/+/, "");
    const filePath = `${ROOT}/${relative || "index.html"}`;
    const file = Bun.file(filePath);
    if (!(await file.exists())) return new Response("Not found", { status: 404 });
    return new Response(file, {
      headers: {
        "cache-control": "no-store",
        "service-worker-allowed": PREFIX,
      },
    });
  },
});

console.log(`Serving ${ROOT} at http://127.0.0.1:${PORT}${PREFIX}`);
