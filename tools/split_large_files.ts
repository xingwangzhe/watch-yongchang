import { createHash } from "node:crypto";

export const MAX_SINGLE_FILE_BYTES = 24_000_000;

export function sha256Bytes(bytes: Uint8Array): string {
  return createHash("sha256").update(bytes).digest("hex");
}

export function splitBytes(
  bytes: Uint8Array,
  maxBytes = MAX_SINGLE_FILE_BYTES,
): Uint8Array[] {
  if (!Number.isSafeInteger(maxBytes) || maxBytes < 1) {
    throw new Error(`Invalid maximum part size: ${maxBytes}`);
  }
  const parts: Uint8Array[] = [];
  for (let offset = 0; offset < bytes.byteLength; offset += maxBytes) {
    parts.push(bytes.slice(offset, Math.min(offset + maxBytes, bytes.byteLength)));
  }
  return parts;
}

export function partName(name: string, index: number): string {
  if (!Number.isSafeInteger(index) || index < 0) {
    throw new Error(`Invalid part index: ${index}`);
  }
  return `${name}.part-${String(index + 1).padStart(3, "0")}`;
}
