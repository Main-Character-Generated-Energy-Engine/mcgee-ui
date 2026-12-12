export function onRequest({ request, env }) {
  // The private relay uses the connecting IP set by Cloudflare for its rate limit.
  const forwarded = new Request(request);
  forwarded.headers.set("X-McGee-Client-IP", request.headers.get("CF-Connecting-IP") || "");
  return env.RELAY.fetch(forwarded);
}
