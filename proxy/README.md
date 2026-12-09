# FishOn vision proxy

Tiny Cloudflare Worker that keeps the Anthropic API key off the phone.
The app POSTs an image + species + hatch width; the Worker builds the
Anthropic request, injects the key, and returns the response.

## Deploy
1. Install wrangler:  `npm i -g wrangler`
2. Log in:            `wrangler login`
3. From this folder:
   - `wrangler secret put ANTHROPIC_API_KEY`   (paste a NEW, capped key)
   - `wrangler secret put FISHON_APP_SECRET`   (paste the value in FishOn/Secrets.swift)
   - `wrangler deploy`
4. wrangler prints the URL, e.g. https://fishon-vision.<you>.workers.dev
   Put that URL into VisionService.swift -> proxyURL.

## Rotate the key later
`wrangler secret put ANTHROPIC_API_KEY` with a new value, redeploy.
No app rebuild needed.
