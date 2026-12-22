# Nano Banana artwork tries

These pictures are the three test tries at recreating the Motherload icon from
the app's chat prompts, drawn with Cloudflare Workers AI using only the allowed
image models: `@cf/black-forest-labs/flux-1-schnell` and
`@cf/black-forest-labs/flux-2-klein-4b`.

They are made by the "Draw the Nano Banana art" workflow
(.github/workflows/nano-banana-art.yml) and written into
artwork/nano-banana/ by scripts/generate_nano_banana_art.py:

- try1_home_key_art.jpg — flux-1-schnell, the Motherload key art prompt
- try2_app_icon_revamp.jpg — flux-2-klein-4b, the revamped app icon prompt
- try3_title_screen.jpg — flux-1-schnell, the title screen artwork prompt

To draw more (or redraw these), run the workflow by hand from the Actions tab
and give it a prompt and a name, or push a change to
scripts/nano-banana-tries.txt. It needs a CLOUDFLARE_API_TOKEN repository
secret with Workers AI access; the account ID is set in the workflow.

## Uploaded photos

artwork/source/icon_source.png (2048x2048) and
artwork/source/home_screen_source.png (1344x2918) are the two photos from the
user's imgur album (https://imgur.com/a/khDmkQ8). The "Convert the artwork
photos" workflow turns them into the pictures the app uses:

- .freemilk/icon.png — the icon at 1024x1024 PNG (the app icon and feed icon)
- Motherload/Art/home_art.png — the home screen at 760x1650 PNG

Push a change to scripts/artwork-png.txt to convert them again.

The converted pictures are committed as .freemilk/icon.png and
Motherload/Art/home_art.png; the app icon shows in Files and on the Springboard
after installing the IPA, and the home screen draws home_art.png when the game
opens.
