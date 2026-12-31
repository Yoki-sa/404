export default {
  fetch(request, env) {
    const path = new URL(request.url).pathname
    if (!/^\/v1\/[a-f0-9]{32}$/.test(path)) return new Response(null, { status: 404 })
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket")
      return new Response(null, { status: 426 })
    return env.ROOMS.get(env.ROOMS.idFromName(path)).fetch(request)
  }
}

// Hibernating sockets hold all state. No database, polling or account keys.
export class Room {
  constructor(ctx) { this.ctx = ctx }

  fetch() {
    if (this.ctx.getWebSockets().length >= 128) return new Response(null, { status: 503 })
    const [client, server] = Object.values(new WebSocketPair())
    this.ctx.acceptWebSocket(server)
    server.send("ready")
    return new Response(null, { status: 101, webSocket: client })
  }

  send(peer, data) {
    try { peer.send(data) } catch { /* closing */ }
  }

  webSocketMessage(ws, msg) {
    // Older clients send just the presets. New clients append four settings and two RGB colors.
    if (typeof msg !== "string" || (msg.length !== 42 && msg.length !== 58) ||
        !/^[a-f0-9]{32}[1-4][1-8][1-8][1-3][1-4][1-3][1-4][1-4][12][12](?:[1-3][1-4][1-3][1-4][a-fA-F0-9]{12})?$/.test(msg))
      return ws.close(1008, "Invalid tag")
    const id = msg.slice(0, 32)
    const old = ws.deserializeAttachment()
    const now = Date.now()
    if (old && (old.id !== id || now - old.time < 200))
      return ws.close(1008, "Invalid update")
    const peers = this.ctx.getWebSockets().filter(p => p !== ws && p.readyState === 1)
    if (!old) {
      for (const peer of peers) {
        if (peer.deserializeAttachment()?.id === id) return ws.close(1008, "In use")
      }
      for (const peer of peers) {
        const data = peer.deserializeAttachment()
        if (data) this.send(ws, data.msg.slice(0, msg.length))
      }
    }
    ws.serializeAttachment({ id, msg, time: now })
    if (old?.msg !== msg) {
      for (const peer of peers) {
        const data = peer.deserializeAttachment()
        if (data) this.send(peer, msg.slice(0, data.msg.length))
      }
    }
    this.send(ws, msg)
  }

  webSocketClose(ws) {
    // Acknowledge the peer's close frame on this Workers compatibility date.
    if (ws.readyState === 2) ws.close(1000, "Closed")
    const data = ws.deserializeAttachment()
    if (!data) return
    ws.serializeAttachment(null)
    const peers = this.ctx.getWebSockets().filter(p => p !== ws && p.readyState === 1)
    if (peers.some(p => p.deserializeAttachment()?.id === data.id)) return
    for (const peer of peers) if (peer.deserializeAttachment()) this.send(peer, data.id)
  }

  webSocketError(ws) { this.webSocketClose(ws) }
}
