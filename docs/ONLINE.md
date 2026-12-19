# Invite-code multiplayer

Windhalos supports one host and up to three guests with WebRTC. The signaling service exchanges a temporary invite, session descriptions and ICE candidates. It does not run the game or store the world. WebRTC attempts a direct path and can use TURN when the networks block a direct connection. The bundled native extension uses UDP for TURN. Networks that block all outbound UDP may prevent invite play. With Cloudflare TURN, invites exchange public candidates because Cloudflare denies relay permissions for private addresses. Use direct IP hosting for a local-network connection. All players use the same Windhalos build. Direct IP hosting and joining continue to use ENet.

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

3. Open `https://<your-worker-host>/v2/health` in a browser. It should return `{"version":2}`. This verifies deployment. To verify TURN, play across separate networks and check Cloudflare Realtime's TURN usage. A successful game can use a direct path and generate no TURN traffic.

## Build player packages on Linux

On the Linux release machine, install both Godot 4.8 release templates through **Editor → Manage Export Templates**. Install `curl`, `zip` and `unzip`, then run this from the repository root. The build uses the official Windhalos service by default. Set `WINDHALOS_SIGNAL_URL` when packaging against another deployment.

```bash
./dev package online
```

Distribute the Linux and Windows archives from `builds/`. The packager checks the service health, verifies the WebRTC Native download by SHA-256, bundles the native libraries, and embeds the public service URL in both builds. The TURN key stays in Cloudflare. Players extract their archive and launch `Play.sh` on Linux or `Windhalos.exe` on Windows. Keep the executable and bundled native library together.

In-game, choose **Esc → Host world → Host by code**, then **Copy invite code**. Up to three guests paste the same code into **Join world**. The code remains active while hosting. A guest can leave and free their slot, and incomplete connections release their reservations within a minute. The top-right ping shows the guest’s round trip to the host or the host’s highest guest ping. Hold **Tab** to see each player’s ping to the host. The host’s own row shows 0 ms.

The Worker limits anonymous room creation to 12 invites per source IP per hour and 1,000 invitations across the service per UTC day. A shared mobile IP can hit the per-IP limit. These limits control room creation. TURN usage is metered separately.

For source play, follow the [Windows editor setup](SETUP-WINDOWS.md) or the [Linux development workflow](DEVELOPMENT.md). Both use the official invite service by default.

## Use another provider

The client uses a versioned HTTPS JSON API. There are no Cloudflare calls in the game. The Worker stores each room in its own Durable Object, so room traffic and concurrent room creation are independent. The host checks for new guests while the room is open. Candidate exchange stops for each connection once it is established. Abandoned rooms expire after 15 minutes. The Worker carries signaling only. TURN carries relayed WebRTC traffic independently of the Worker.

To change **TURN providers**, configure the Worker with an `ICE_URL` and optional `ICE_TOKEN` secret. It sends an authenticated POST to that HTTPS endpoint, which returns `{"iceServers":[...]}` with standard WebRTC STUN/TURN URLs and short-lived credentials. This overrides Cloudflare TURN credentials. For STUN-only testing, leave all TURN and ICE provider settings unset and optionally set `STUN_URL`.

To move **signaling** away from Cloudflare, implement the following API or reuse [the room logic](../services/signaling/room.mjs). Replace the [Cloudflare adapter](../services/signaling/worker.mjs) with another HTTPS adapter and a store that serializes operations per room. Then change the game’s service URL. Keep TURN or change it independently. Existing matches keep their active WebRTC connection, and new invites can be created on the new service.

| Request | Input | Response |
| --- | --- | --- |
| `GET /v2/health` | — | `{version: 2}` |
| `POST /v2/rooms` | `{protocol}` | `{code, token, iceServers, protocol}` |
| `POST /v2/rooms/{code}/join` | A twelve-character uppercase hex code in the path and `{protocol, nonce}` for safe retries | `{id, token, iceServers, protocol}` |
| `POST /v2/rooms/{code}/list` | Host `{token}` | `{guests}`, an array of reserved and connected guest IDs |
| `POST /v2/rooms/{code}/exchange` | `{token, id, from, after, signals}`. Only hosts need to supply `id`. | `{received, signals}` |
| `POST /v2/rooms/{code}/ready` | Host `{token, id}` to confirm the connection | `{}` |
| `POST /v2/rooms/{code}/close` | Guest `{token}` releases a slot. Host `{token, id}` releases one guest or omits `id` to close the room. | `{}` |

`from` is the zero-based position of the first outgoing signal in the local stream. `after` is the count of remote signals consumed. `received` is the count accepted by the service from the local stream. Replaying a batch at the same offset must preserve a single copy. A description is `{kind, sdp}` with kind `offer` from the host or `answer` from the guest. A candidate is `{kind: "ice", media, index, candidate}`. The server assigns each guest a fresh integer ID starting at 2, and signaling streams are independent per guest. Host listing renews the room lease. Return errors as `{error: "message"}` with an appropriate HTTP status. Session tokens authorize only their own room and role.

For voluntary host handoff, `POST /v2/rooms/{code}/handoff` accepts the current host token, the transaction `id`, and the replacement invite `code`. It records the transaction and redirects subsequent joins to the replacement room. `POST /v2/rooms/{code}/decision` with the transaction `id` returns the recorded redirect and whether the old room has expired. The checkpoint is transferred between peers. The Worker stores the routing decision.

Older releases continue to use the one-guest v1 API. Players in a room must use matching builds. The server checks the multiplayer protocol before reserving a guest slot.

## Test locally

From the repository root:

```bash
node --test services/signaling/room.test.mjs
```

For the four-process game check, install the native extension, then in `services/signaling` start a local Worker:

```bash
npx wrangler@4 dev --port 8787
```

In a second terminal from the repository root with a Vulkan display:

```bash
WINDHALOS_SIGNAL_URL=http://127.0.0.1:8787 ./dev test integration rtc
```

This exercises the real invite UI, direct WebRTC, ping, a chunked world snapshot, shared gathering and guest save isolation, roster, and rejoining on the same code. The local Worker needs no TURN credentials. For an internet test using the deployed Worker, use a package with the production URL, then join from a computer on a different network.


For the world-transfer integration check against the same local Worker:

```bash
WINDHALOS_SIGNAL_URL=http://127.0.0.1:8787 ./dev test integration handoff
```

It checks an incomplete upload, a complete merge and recovery claim, and an invite handoff with the former host and the remaining guests reconnecting. Use a Worker deployed from this revision for handoff testing.

### Transfer test cases

| Case | Expected result | Check |
| --- | --- | --- |
| Join without merging | The guest's local slots remain untouched. | LAN and invite integration |
| Incompatible seed or generator | Reject the request before accepting a transfer. | Merge validation |
| Overlapping placements and filled chest | Keep the host site, and put the other chest and its contents in recovery once. | Merge regression |
| Disconnect after the first upload chunk | No world changes are committed. The donor can reconnect and retry. | Handoff integration |
| Disk write fails | Keep the current world and the donor slot. | Merge regression |
| Confirmation is lost after the host saves | Reopening finds the transaction receipt. A repeated merge or retirement cannot duplicate items or delete an edited source. | Merge regression and receipt lookup |
| Backpack is full | Leave unclaimed recovery in the host's save. | Merge regression |
| Guest declines the handoff | Original host and save stay available. A fresh offer can succeed. | Handoff integration |
| Handoff succeeds with other guests connected | Keep the checkpoint, recovery data and guest packs. Guests reconnect, and the former host can use the original invite during the redirect window. | Handoff integration |
| Host or target loses power around the ownership change | Restart against the same service. Resolve the durable decision before either slot resumes. | Manual two-machine test |
| One guest cannot reach the new host | The new host and reachable guests continue. The affected guest can retry using the invite. | Manual two-network test |
