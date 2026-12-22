#!/usr/bin/env python3
"""Draw the Motherload artwork tries with Cloudflare Workers AI.

Only the allowed image models are used: @cf/black-forest-labs/flux-1-schnell
and @cf/black-forest-labs/flux-2-klein-4b. The account ID and the API token
come from the CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_API_TOKEN environment
variables the workflow sets. The pictures are written into artwork/nano-banana/.
"""
import base64
import json
import os
import sys
import urllib.request
import uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "artwork", "nano-banana")

SCHNELL = "@cf/black-forest-labs/flux-1-schnell"
KLEIN = "@cf/black-forest-labs/flux-2-klein-4b"

# The three tries from the icon test, with the prompts as they were sent.
TRIES = [
    ("try1_home_key_art", SCHNELL,
     "Motherload key art: the classic Motherload title logo in bold gold "
     "letters over a close-up of the player's mining pod with its spinning "
     "drill bit, deep in the brown Mars rock with gem ore glinting around, "
     "warm lamp light, rich cartoon shading, like XGen Studios' Flash "
     "classic turned into a mobile app icon."),
    ("try2_app_icon_revamp", KLEIN,
     "Motherload app icon, revamped: chunky gold MOTHERLOAD wordmark "
     "riveted on steel, the miner's pod front and center with a massive "
     "steel drill pointing out, colourful ore veins and gem pockets in the "
     "cave walls, dramatic lighting, polished illustration in the "
     "original's warm brown and amber palette."),
    ("try3_title_screen", SCHNELL,
     "Motherload title screen artwork: the drill pod bursting through the "
     "rock toward the viewer, huge gold MOTHERLOAD logo above, sparkles of "
     "gold, ruby, emerald and amazonite crystals around, Mars cave "
     "background, the feel of the original Motherload Flash game."),
]


def draw(model, prompt):
    account = os.environ["CLOUDFLARE_ACCOUNT_ID"]
    token = os.environ["CLOUDFLARE_API_TOKEN"]
    url = "https://api.cloudflare.com/client/v4/accounts/{0}/ai/run/{1}".format(account, model)
    headers = {"Authorization": "Bearer {0}".format(token)}
    if model == SCHNELL:
        body = json.dumps({"prompt": prompt, "steps": 4}).encode("utf-8")
        headers["Content-Type"] = "application/json"
    else:
        # flux-2-klein-4b on Workers AI takes a multipart form.
        boundary = "----motherload" + uuid.uuid4().hex
        body = (
            "--{0}\r\n"
            'Content-Disposition: form-data; name="prompt"\r\n\r\n'
            "{1}\r\n"
            "--{0}--\r\n"
        ).format(boundary, prompt).encode("utf-8")
        headers["Content-Type"] = "multipart/form-data; boundary={0}".format(boundary)
    request = urllib.request.Request(url, data=body, headers=headers, method="POST")
    with urllib.request.urlopen(request, timeout=300) as response:
        data = response.read()
        kind = response.headers.get("Content-Type", "")
        neurons = response.headers.get("cf-ai-neurons", "unknown")
    if "json" not in kind:
        print("{0}: {1} bytes, {2} Neurons".format(model, len(data), neurons))
        return data
    payload = json.loads(data)
    if not payload.get("success", False):
        raise RuntimeError("{0}: {1}".format(model, payload.get("errors")))
    image = payload["result"]["image"]
    if isinstance(image, str) and image.startswith("data:"):
        image = image.split(",", 1)[1]
    picture = base64.b64decode(image)
    print("{0}: {1} bytes, {2} Neurons".format(model, len(picture), neurons))
    return picture


def main():
    os.makedirs(OUT, exist_ok=True)
    tries = list(TRIES)
    extra = os.environ.get("EXTRA_PROMPT", "").strip()
    if extra:
        name = os.environ.get("EXTRA_NAME", "").strip() or "extra"
        tries.append((name, SCHNELL, extra))
    for name, model, prompt in tries:
        picture = draw(model, prompt)
        path = os.path.join(OUT, name + ".jpg")
        with open(path, "wb") as handle:
            handle.write(picture)
        print("Wrote {0}".format(os.path.relpath(path, ROOT)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
