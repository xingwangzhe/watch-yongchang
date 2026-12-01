#!/usr/bin/env bun
import sharp from "sharp";
import { writeFile } from "node:fs/promises";

const [firstPath, secondPath, runtimePath, outputPath, previewPath, metadataPath] =
  Bun.argv.slice(2);
if (!firstPath || !secondPath || !runtimePath || !outputPath || !previewPath || !metadataPath) {
  throw new Error(
    "usage: build_ashi_attack.ts FIRST_4X1 SECOND_4X1 RUNTIME_WEBP OUTPUT_WEBP PREVIEW_PNG METADATA_JSON",
  );
}

const FRAME = 128;
const COLUMNS = 8;
const ROWS = 3;
const SOURCE_COLUMNS = 4;
const TARGET_ROW = 1;
const ALPHA_FLOOR = 24;
const MIN_COMPONENT = 40;
const BODY_COMPONENT = 1500;
const BASELINE = 124;
const TARGET_HALF_WIDTH = 58;
const TARGET_HEIGHT = 118;
const EDGE_GUARD = 24;

type Component = {
  indices: number[];
  minX: number;
  minY: number;
  maxX: number;
  maxY: number;
  centroidX: number;
  area: number;
};

type Frame = {
  source: string;
  sourceColumn: number;
  sourceBbox: [number, number, number, number];
  width: number;
  height: number;
  rgba: Buffer;
};

function keyMagenta(rgba: Buffer): void {
  for (let i = 0; i < rgba.length; i += 4) {
    const red = rgba[i];
    const green = rgba[i + 1];
    const blue = rgba[i + 2];
    const alpha = rgba[i + 3];
    if (alpha === 0) continue;
    const distance = Math.hypot(255 - red, green, 255 - blue);
    const distanceKey = Math.max(0, Math.min(1, (distance - 24) / 72));
    const chroma = Math.min(red, blue) - green;
    const chromaKey =
      Math.min(red, blue) > 120
        ? Math.max(0, Math.min(1, (95 - chroma) / 48))
        : 1;
    const keyed = Math.min(distanceKey, chromaKey);
    rgba[i + 3] = Math.round(alpha * keyed);
    if (rgba[i + 3] === 0) {
      rgba[i] = 0;
      rgba[i + 1] = 0;
      rgba[i + 2] = 0;
    }
  }
}

function clearCellEdges(rgba: Buffer, width: number, height: number): void {
  if (width % SOURCE_COLUMNS !== 0) {
    throw new Error(`source width ${width} is not divisible by ${SOURCE_COLUMNS}`);
  }
  const cellWidth = width / SOURCE_COLUMNS;
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const offset = x % cellWidth;
      if (offset >= EDGE_GUARD && offset < cellWidth - EDGE_GUARD) continue;
      const index = (y * width + x) * 4;
      rgba[index] = 0;
      rgba[index + 1] = 0;
      rgba[index + 2] = 0;
      rgba[index + 3] = 0;
    }
  }
}

function componentsInRow(rgba: Buffer, width: number, height: number): Component[] {
  const visited = new Uint8Array(width * height);
  const result: Component[] = [];
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const start = y * width + x;
      if (visited[start] || rgba[start * 4 + 3] < ALPHA_FLOOR) continue;
      const stack: Array<[number, number]> = [[x, y]];
      const indices: number[] = [];
      visited[start] = 1;
      let minX = x;
      let minY = y;
      let maxX = x;
      let maxY = y;
      while (stack.length) {
        const [cx, cy] = stack.pop()!;
        indices.push(cy * width + cx);
        minX = Math.min(minX, cx);
        minY = Math.min(minY, cy);
        maxX = Math.max(maxX, cx);
        maxY = Math.max(maxY, cy);
        for (let dy = -1; dy <= 1; dy += 1) {
          for (let dx = -1; dx <= 1; dx += 1) {
            if (dx === 0 && dy === 0) continue;
            const nx = cx + dx;
            const ny = cy + dy;
            if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
            const next = ny * width + nx;
            if (visited[next] || rgba[next * 4 + 3] < ALPHA_FLOOR) continue;
            visited[next] = 1;
            stack.push([nx, ny]);
          }
        }
      }
      let weightedX = 0;
      let mass = 0;
      for (const index of indices) {
        const alpha = rgba[index * 4 + 3];
        weightedX += (index % width) * alpha;
        mass += alpha;
      }
      result.push({
        indices,
        minX,
        minY,
        maxX,
        maxY,
        centroidX: weightedX / Math.max(1, mass),
        area: indices.length,
      });
    }
  }
  return result;
}

function crop(
  source: Buffer,
  sourceWidth: number,
  x0: number,
  y0: number,
  width: number,
  height: number,
): Buffer {
  const result = Buffer.alloc(width * height * 4);
  for (let y = 0; y < height; y += 1) {
    source.copy(
      result,
      y * width * 4,
      ((y0 + y) * sourceWidth + x0) * 4,
      ((y0 + y) * sourceWidth + x0 + width) * 4,
    );
  }
  return result;
}

function massAnchor(rgba: Buffer, width: number, height: number): number {
  const columns = new Float64Array(width);
  let total = 0;
  for (let y = 0; y < height; y += 1) {
    for (let x = 0; x < width; x += 1) {
      const alpha = rgba[(y * width + x) * 4 + 3];
      if (alpha < ALPHA_FLOOR) continue;
      columns[x] += alpha;
      total += alpha;
    }
  }
  let accumulated = 0;
  for (let x = 0; x < width; x += 1) {
    accumulated += columns[x];
    if (accumulated >= total / 2) return x + 0.5;
  }
  return width / 2;
}

function overlapX(a: Component, b: Component): number {
  return Math.max(0, Math.min(a.maxX, b.maxX) - Math.max(a.minX, b.minX) + 1);
}

async function extractFrames(path: string, label: string): Promise<Frame[]> {
  const { data, info } = await sharp(path).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const rgba = Buffer.from(data);
  keyMagenta(rgba);
  clearCellEdges(rgba, info.width, info.height);
  const components = componentsInRow(rgba, info.width, info.height).filter(
    (component) => component.area >= MIN_COMPONENT,
  );
  const bodies = components
    .filter((component) => component.area >= BODY_COMPONENT)
    .sort((a, b) => a.minX - b.minX);
  if (bodies.length !== SOURCE_COLUMNS) {
    throw new Error(
      `${label}: expected ${SOURCE_COLUMNS} body components, got ${bodies.length}: ` +
        JSON.stringify(
          bodies.map((body) => ({
            area: body.area,
            bbox: [body.minX, body.minY, body.maxX - body.minX + 1, body.maxY - body.minY + 1],
          })),
        ),
    );
  }
  const groups = bodies.map(() => [] as Component[]);
  for (const component of components) {
    let best = 0;
    let bestScore = -1;
    for (let index = 0; index < bodies.length; index += 1) {
      const body = bodies[index];
      const overlap = overlapX(component, body);
      const distance = Math.abs(component.centroidX - body.centroidX);
      const score = overlap * 100000 - distance;
      if (score > bestScore) {
        bestScore = score;
        best = index;
      }
    }
    groups[best].push(component);
  }
  return groups.map((group, index) => {
    const minX = Math.min(...group.map((component) => component.minX));
    const minY = Math.min(...group.map((component) => component.minY));
    const maxX = Math.max(...group.map((component) => component.maxX));
    const maxY = Math.max(...group.map((component) => component.maxY));
    const width = maxX - minX + 1;
    const height = maxY - minY + 1;
    const mask = new Uint8Array(width * height);
    for (const component of group) {
      for (const sourceIndex of component.indices) {
        const sx = sourceIndex % info.width;
        const sy = Math.floor(sourceIndex / info.width);
        mask[(sy - minY) * width + (sx - minX)] = 1;
      }
    }
    const cropped = crop(rgba, info.width, minX, minY, width, height);
    for (let pixel = 0; pixel < width * height; pixel += 1) {
      if (!mask[pixel]) cropped[pixel * 4 + 3] = 0;
    }
    return {
      source: path,
      sourceColumn: index,
      sourceBbox: [minX, minY, width, height],
      width,
      height,
      rgba: cropped,
    };
  });
}

const first = await extractFrames(firstPath, "first strip");
const second = await extractFrames(secondPath, "second strip");
const plan = [...first, ...second];

const anchors = plan.map((frame) => massAnchor(frame.rgba, frame.width, frame.height));
const maxHalfWidth = Math.max(
  ...plan.map((frame, index) => Math.max(anchors[index], frame.width - anchors[index])),
);
const maxHeight = Math.max(...plan.map((frame) => frame.height));
const scale = Math.min(TARGET_HALF_WIDTH / maxHalfWidth, TARGET_HEIGHT / maxHeight);

const row = Buffer.alloc(COLUMNS * FRAME * FRAME * 4);
const frames = plan.map((frame, column) => {
  const width = Math.max(1, Math.round(frame.width * scale));
  const height = Math.max(1, Math.round(frame.height * scale));
  const rgba = Buffer.alloc(width * height * 4);
  for (let y = 0; y < height; y += 1) {
    const sourceY = Math.min(frame.height - 1, Math.floor((y * frame.height) / height));
    for (let x = 0; x < width; x += 1) {
      const sourceX = Math.min(frame.width - 1, Math.floor((x * frame.width) / width));
      frame.rgba.copy(
        rgba,
        (y * width + x) * 4,
        (sourceY * frame.width + sourceX) * 4,
        (sourceY * frame.width + sourceX) * 4 + 4,
      );
    }
  }
  const anchor = massAnchor(rgba, width, height);
  const left = column * FRAME + Math.round(FRAME / 2 - anchor);
  const top = BASELINE - height;
  if (left < column * FRAME || left + width > (column + 1) * FRAME || top < 0) {
    throw new Error(`frame ${column} exceeds runtime cell: ${JSON.stringify({ left, top, width, height })}`);
  }
  for (let y = 0; y < height; y += 1) {
    rgba.copy(
      row,
      ((top + y) * COLUMNS * FRAME + left) * 4,
      y * width * 4,
      (y + 1) * width * 4,
    );
  }
  return {
    row: TARGET_ROW,
    column,
    source: frame.source,
    source_column: frame.sourceColumn,
    source_bbox: frame.sourceBbox,
    bbox: [left, TARGET_ROW * FRAME + top, width, height],
    runtime_horizontal_mass_anchor: anchor + (left - column * FRAME),
  };
});

const existing = await sharp(runtimePath).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
if (existing.info.width !== COLUMNS * FRAME || existing.info.height !== ROWS * FRAME) {
  throw new Error(
    `runtime size mismatch: ${existing.info.width}x${existing.info.height}, expected ${
      COLUMNS * FRAME
    }x${ROWS * FRAME}`,
  );
}
const sheet = Buffer.from(existing.data);
row.copy(sheet, TARGET_ROW * FRAME * COLUMNS * FRAME * 4);

await sharp(sheet, {
  raw: { width: COLUMNS * FRAME, height: ROWS * FRAME, channels: 4 },
})
  .webp({ lossless: true, method: 6 })
  .toFile(outputPath);

const checker = Buffer.alloc(COLUMNS * FRAME * ROWS * FRAME * 4);
for (let y = 0; y < ROWS * FRAME; y += 1) {
  for (let x = 0; x < COLUMNS * FRAME; x += 1) {
    const shade = ((x >> 4) + (y >> 4)) % 2 ? 176 : 224;
    const index = (y * COLUMNS * FRAME + x) * 4;
    checker[index] = shade;
    checker[index + 1] = shade;
    checker[index + 2] = shade;
    checker[index + 3] = 255;
  }
}
for (let y = 0; y < ROWS * FRAME; y += 1) {
  for (let x = 0; x < COLUMNS * FRAME; x += 1) {
    const index = (y * COLUMNS * FRAME + x) * 4;
    const alpha = sheet[index + 3] / 255;
    for (let channel = 0; channel < 3; channel += 1) {
      checker[index + channel] = Math.round(
        sheet[index + channel] * alpha + checker[index + channel] * (1 - alpha),
      );
    }
  }
}
await sharp(checker, {
  raw: { width: COLUMNS * FRAME, height: ROWS * FRAME, channels: 4 },
})
  .png()
  .toFile(previewPath);

await writeFile(
  metadataPath,
  JSON.stringify(
    {
      sources: [
        { path: firstPath, label: "frames 1-4" },
        { path: secondPath, label: "frames 5-8" },
      ],
      runtime: outputPath,
      replaced_row: TARGET_ROW,
      columns: COLUMNS,
      cell_size: [FRAME, FRAME],
      scale,
      max_source_half_width: maxHalfWidth,
      max_source_height: maxHeight,
      edge_guard_pixels: EDGE_GUARD,
      frames,
      note:
        "Frames 1-4 use the shield-press reference strip; frames 5-8 continue with sword wind-up, cross-body slash and recovery. Cell boundary lines are cleared before component extraction.",
    },
    null,
    2,
  ),
);

console.log(
  JSON.stringify(
    {
      outputPath,
      previewPath,
      metadataPath,
      scale,
      maxHalfWidth,
      maxHeight,
      frames,
    },
    null,
    2,
  ),
);
