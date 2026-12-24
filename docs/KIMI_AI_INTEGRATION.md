# Kimi AI integration plan

## Goal
Add an optional ZERO SURVIVORS in-game AI assistant. This is an assistant feature, not an AI-controlled combat advantage.

## Architecture
- Godot Android client sends a short text request to the existing Cloudflare Worker.
- Cloudflare Worker authenticates the player, validates request size and rate limits, then calls the Kimi/Moonshot API.
- Store the Kimi API key only as a Cloudflare Worker secret named KIMI_API_KEY. Never put it in Godot resources, Android assets, GitHub, logs, or client settings.
- Worker returns a bounded text response to the game client.
- Do not send passwords, Firebase tokens, private chat, or unnecessary player data to Kimi.

## Initial MVP
- Landscape-only assistant panel with open/close control.
- Text questions about controls, map locations, missions, accessibility, and game rules.
- Short responses; clear loading, timeout, offline, and error states.
- Per-player rate limits and maximum input/output lengths.
- AI assistant cannot issue server gameplay commands, change inventory, grant rewards, or control another player's character.
- Voice input/output and conversational NPCs are later optional features, not part of the first release.

## Before implementation
1. Confirm the exact Kimi/Moonshot API endpoint, model name, and current request format from official provider documentation.
2. Obtain an API key through an account that is eligible to use the service; involve a parent/guardian if required by provider age or payment terms.
3. Add the key to Cloudflare Worker secrets, never to the repository.
4. Implement and test the Worker proxy, then connect the Godot UI.
5. Test abuse controls, timeouts, offline behavior, and ensure no secrets appear in client builds or logs.

## Status
Design documented only. No Kimi API key has been configured, no Worker has been changed or deployed, and no in-game UI has been connected.
