# Invite-code multiplayer

Windhalos can connect two players with WebRTC. The signaling service exchanges a temporary invite, session descriptions and ICE candidates. It does not run the game or store the world. WebRTC attempts a direct path and can use TURN when the networks block a direct connection. The bundled native extension uses UDP for TURN. Networks that block all outbound UDP may prevent invite play. Both players use the same Windhalos build. Direct IP hosting and joining continue to use ENet.

## Deploy to Cloudflare

1. Install Node.js 22 or newer and create a Cloudflare account. From the repository root, run the following commands.

   ```bash
   cd services/signaling
   npx wrangler@4 login
   npx wrangler@4 deploy
   ```

   The Worker configuration creates a SQLite Durable Object namespace. Save the HTTPS URL Wrangler prints, such as `https://windhalos-signaling.example.workers.dev`.

2. In the Cloudflare dashboard, open **Realtime → TURN Server** and create a TURN key. The TURN key ID and key secret are different values. Set both in the Worker.

   ```bash
   npx wrangler@4 secret put TURN_KEY_ID
   npx wrangler@4 secret put TURN_KEY_API_TOKEN
   ```

   The Worker exchanges these for short-lived client credentials. Keep the TURN key secret on the Worker. TURN usage and Workers usage have separate quotas. Check the [current Realtime pricing](https://developers.cloudflare.com/realtime/sfu/platform/pricing/) and [Workers limits](https://developers.cloudflare.com/workers/platform/limits/). See [Cloudflare's TURN setup](https://developers.cloudflare.com/realtime/turn/generate-credentials/) for the dashboard and credential API.

3. Open `https://<your-worker-host>/v1/health` in a browser. It should return `{"version":1}`. This verifies deployment. To verify TURN, play from two separate networks and check Cloudflare Realtime's TURN usage. A successful game can use a direct path and generate no TURN traffic.

## Package for players

On the release machine, install both Godot 4.8 release templates through **Editor → Manage Export Templates**. Install `curl`, `zip` and `unzip`, then run this from the repository root with the deployed Worker URL.

```bash
WINDHALOS_SIGNAL_URL=https://your-worker.workers.dev ./dev package online
```

Distribute the Linux and Windows archives from `builds/`. The packager checks the service health, verifies the WebRTC Native download by SHA-256, bundles the native libraries, and embeds the public service URL in both builds. The TURN key stays in Cloudflare. Players extract their archive and launch `Play.sh` on Linux or `Windhalos.exe` on Windows. Keep the executable and bundled native library together.

In-game, choose **Esc → Host world → Host by code**, then **Copy invite code**. The guest pastes the code into **Join world**. Each code admits one guest and expires after 15 minutes. Start a new invite after a guest leaves. The top-right ping measures the connection, and **Tab** shows the player list.

The Worker limits anonymous room creation to 12 invites per source IP per hour and 1,000 invitations across the service per UTC day. A shared mobile IP can hit the per-IP limit. These limits control room creation. TURN usage is metered separately.

For development from source, extract the [Godot WebRTC Native 1.2.2 extension](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) into `game/`, then set `WINDHALOS_SIGNAL_URL` in the launch environment. This also overrides an embedded URL for testing or migration.

## Use another provider

The client uses a versioned HTTPS JSON API. There are no Cloudflare calls in the game. The Worker stores each room in its own Durable Object, so room traffic and concurrent room creation are independent. Signaling polling stops once peers connect and idle rooms expire. The Worker carries signaling only. TURN carries relayed WebRTC traffic independently of the Worker.

To change **TURN providers**, configure the Worker with an `ICE_URL` and optional `ICE_TOKEN` secret. It sends an authenticated POST to that HTTPS endpoint, which returns `{"iceServers":[...]}` with standard WebRTC STUN/TURN URLs and short-lived credentials. This overrides Cloudflare TURN credentials. For STUN-only testing, leave all TURN and ICE provider settings unset and optionally set `STUN_URL`.

To move **signaling** away from Cloudflare, implement the following API or reuse [the room logic](../services/signaling/room.mjs). Replace the [Cloudflare adapter](../services/signaling/worker.mjs) with another HTTPS adapter and a store that serializes operations per room. Then change the game’s service URL. Keep TURN or change it independently. Existing matches keep their active WebRTC connection, and new invites can be created on the new service.

| Request | Input | Response |
| --- | --- | --- |
| `GET /v1/health` | — | `{version: 1}` |
| `POST /v1/rooms` | Empty JSON object | `{code, token, iceServers, expiresIn}` |
| `POST /v1/rooms/{code}/join` | A twelve-character uppercase hex code in the path | `{token, iceServers, expiresIn}` |
| `POST /v1/rooms/{code}/exchange` | `{token, from, after, signals}` | `{received, signals}` |
| `POST /v1/rooms/{code}/close` | `{token}` | `{}` |

`from` is the zero-based position of the first outgoing signal in the local stream. `after` is the count of remote signals consumed. `received` is the count accepted by the service from the local stream. Replaying a batch at the same offset must preserve a single copy. A description is `{kind, sdp}` with kind `offer` from the host or `answer` from the guest. A candidate is `{kind: "ice", media, index, candidate}`. Expiration is returned in seconds. Return errors as `{error: "message"}` with an appropriate HTTP status. Session tokens authorize only their own room and role.

## Test locally

From the repository root:

```bash
node --test services/signaling/room.test.mjs
```

For the two-process game check, install the native extension, then in `services/signaling` start a local Worker:

```bash
npx wrangler@4 dev --port 8787
```

In a second terminal from the repository root with a Vulkan display:

```bash
WINDHALOS_SIGNAL_URL=http://127.0.0.1:8787 ./dev test integration rtc
```

This exercises the real invite UI, direct WebRTC, ping, a chunked world snapshot, shared gathering and guest save isolation. The local Worker needs no TURN credentials. For an internet test using the deployed Worker, use a package with the production URL, then join from a second computer on a different network.
