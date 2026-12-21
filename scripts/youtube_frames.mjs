// Grabs frames from the Motherload full-game video through the tools of
// https://github.com/JCodesMore/youtube-for-ai-agents, which talk to YouTube
// without an API key, so the port can be compared with the video.
import { mkdirSync, writeFileSync } from 'node:fs';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js';

const URL = 'https://youtu.be/ODyjav1ZGNc';
const OUT = 'video-review';

mkdirSync(OUT, { recursive: true });

const transport = new StdioClientTransport({
  command: 'npx',
  args: ['-y', '@jcodesmore/youtube-for-ai-agents'],
});
const client = new Client({ name: 'motherload-frames', version: '1.0.0' });
await client.connect(transport);

const { tools } = await client.listTools();
console.log('tools:', tools.map((tool) => tool.name).join(', '));

// Every two minutes over the run, ten at a time, which is the tool's limit.
const wanted = [];
for (let second = 30; second <= 4300; second += 120) wanted.push(second);

let saved = 0;
for (let index = 0; index < wanted.length; index += 10) {
  const times = wanted.slice(index, index + 10);
  const result = await client.callTool({
    name: 'youtube_get_frames',
    arguments: { videoId: URL, times, quality: '480p' },
  });
  let clock = 'unknown';
  for (const item of result.content ?? []) {
    if (item.type === 'text') {
      console.log(item.text);
      const match = String(item.text).match(/^Frame at ([0-9:]+)/);
      if (match) clock = match[1];
    } else if (item.type === 'image' && item.data) {
      const name = `frame_${clock.replace(/:/g, '-')}.jpg`;
      writeFileSync(`${OUT}/${name}`, Buffer.from(item.data, 'base64'));
      saved += 1;
      console.log('saved', name);
    }
  }
}

console.log('Grabbed', saved, 'frames');
await client.close();
