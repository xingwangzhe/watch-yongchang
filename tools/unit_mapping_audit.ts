import { join, relative } from "node:path";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import sharp from "sharp";

const ROOT = join(import.meta.dir, "..");
const GAME = join(ROOT, "game");
const REPORT = join(ROOT, "pixel-art/full_composed_atlas/MAPPING_AUDIT_RUNTIME.csv");

type Actor = Record<string, unknown>;
type Catalog = {
	name: string;
	path: string;
	rootKey: string;
	orderKey: string;
};

const CATALOGS: Catalog[] = [
	{
		name: "character",
		path: join(GAME, "data/characters.json"),
		rootKey: "characters",
		orderKey: "card_order",
	},
	{
		name: "mercenary",
		path: join(GAME, "data/mercenaries.json"),
		rootKey: "mercenaries",
		orderKey: "mercenary_order",
	},
	{
		name: "enemy",
		path: join(GAME, "data/enemies.json"),
		rootKey: "enemies",
		orderKey: "enemy_order",
	},
];

function gamePath(value: unknown): string {
	const text = String(value ?? "");
	if (!text.startsWith("res://")) return "";
	return join(GAME, text.slice("res://".length));
}

async function sheetSize(path: string): Promise<{ width: number; height: number } | null> {
	if (!path) return null;
	try {
		const meta = await sharp(path).metadata();
		if (!meta.width || !meta.height) return null;
		return { width: meta.width, height: meta.height };
	} catch {
		return null;
	}
}

function positiveInt(value: unknown): number | null {
	const parsed = Number(value);
	return Number.isInteger(parsed) && parsed > 0 ? parsed : null;
}

function nonNegativeInt(value: unknown): number | null {
	const parsed = Number(value);
	return Number.isInteger(parsed) && parsed >= 0 ? parsed : null;
}

async function validateRow(
	errors: string[],
	field: string,
	pathValue: unknown,
	columnsValue: unknown,
	rowsValue: unknown,
	rowValue: unknown,
	frameCountValue?: unknown,
	expectedColumns = 8,
): Promise<void> {
	const path = gamePath(pathValue);
	const columns = positiveInt(columnsValue);
	const rows = positiveInt(rowsValue);
	const row = nonNegativeInt(rowValue);
	if (!path) {
		errors.push(`${field}: missing res:// path`);
		return;
	}
	if (columns === null || rows === null || row === null) {
		errors.push(`${field}: invalid columns/rows/row`);
		return;
	}
	if (expectedColumns > 0 && columns !== expectedColumns) {
		errors.push(`${field}: expected ${expectedColumns} columns, got ${columns}`);
	}
	if (row >= rows) errors.push(`${field}: row ${row} outside ${rows} rows`);
	const size = await sheetSize(path);
	if (!size) {
		errors.push(`${field}: missing or unreadable ${relative(ROOT, path)}`);
		return;
	}
	if (size.width !== columns * 128 || size.height !== rows * 128) {
		errors.push(
			`${field}: ${size.width}x${size.height} does not match ${columns}x${rows} 128px cells`,
		);
	}
	if (frameCountValue !== undefined) {
		const frameCount = positiveInt(frameCountValue);
		if (frameCount === null || frameCount !== 8) {
			errors.push(`${field}: expected 8 animation frames`);
		}
	}
}

async function validateCatalog(catalog: Catalog, codex: Record<string, unknown>): Promise<string[]> {
	const data = JSON.parse(await readFile(catalog.path, "utf8")) as Record<string, unknown>;
	const actors = data[catalog.rootKey] as Record<string, Actor> | undefined;
	if (!actors) throw new Error(`${catalog.path}: missing ${catalog.rootKey}`);
	const order = (codex[catalog.orderKey] as string[] | undefined) ?? [];
	const rows: string[] = ["catalog,id,visual_sheet,visual_row,attack_sheet,attack_row,status,errors"];
	const errorsByActor: string[][] = [];
	for (const id of Object.keys(actors).sort()) {
		const actor = actors[id];
		const errors: string[] = [];
		const spriteSheet = String(actor.sprite_sheet ?? "");
		const attackSheet = String(actor.attack_sheet ?? "");
		await validateRow(
			errors,
			"sprite",
			spriteSheet,
			actor.sprite_columns ?? 8,
			actor.sprite_rows,
			actor.sprite_row ?? 0,
			actor.sprite_frames,
		);
		await validateRow(
			errors,
			"attack",
			attackSheet,
			actor.attack_columns ?? 8,
			actor.attack_rows,
			actor.attack_row ?? 0,
			actor.sprite_frames,
		);
		if (String(actor.battle_idle ?? "") !== spriteSheet) {
			errors.push("battle_idle: must use the same identified atlas as sprite_sheet");
		}
		if (String(actor.battle_walk ?? "") !== spriteSheet) {
			errors.push("battle_walk: must use the same identified atlas as sprite_sheet");
		}
		if (actor.codex_portrait_sheet) {
			const portraitColumns = positiveInt(actor.codex_portrait_columns ?? 8);
			const portraitFrame = nonNegativeInt(actor.codex_portrait_frame ?? 0);
			await validateRow(
				errors,
				"codex_portrait",
				actor.codex_portrait_sheet,
				portraitColumns,
				actor.codex_portrait_rows ?? 1,
				actor.codex_portrait_row ?? 0,
				undefined,
				0,
			);
			if (portraitColumns === null || portraitFrame === null || portraitFrame >= portraitColumns) {
				errors.push(`codex_portrait: frame ${actor.codex_portrait_frame ?? 0} outside its row`);
			}
		}
		const requiresCodex = catalog.name !== "character" || Boolean(actor.selectable);
		if (requiresCodex && !order.includes(id)) {
			errors.push(`codex: ${catalog.orderKey} is missing ${id}`);
		}
		errorsByActor.push(errors);
		rows.push(
			[
				catalog.name,
				id,
				relative(GAME, gamePath(spriteSheet)),
				String(actor.sprite_row ?? 0),
				relative(GAME, gamePath(attackSheet)),
				String(actor.attack_row ?? 0),
				errors.length === 0 ? "ok" : "error",
				errors.join(" | "),
			]
				.map((value) => `"${value.replaceAll('"', '""')}"`)
				.join(","),
		);
	}
	for (const id of order) {
		if (!actors[id]) {
			errorsByActor.push([`codex: ${catalog.orderKey} lists unknown ${id}`]);
		}
	}
	await mkdir(join(ROOT, "pixel-art/full_composed_atlas"), { recursive: true });
	await writeFile(
		`${REPORT.replace(/\.csv$/, `-${catalog.name}.csv`)}`,
		`${rows.join("\n")}\n`,
	);
	return errorsByActor.flat();
}

if (import.meta.main) {
	const codex = JSON.parse(await readFile(join(GAME, "data/codex.json"), "utf8")) as Record<
		string,
		unknown
	>;
	const allErrors: string[] = [];
	const allRows: string[] = ["catalog,id,visual_sheet,visual_row,attack_sheet,attack_row,status,errors"];
	for (const catalog of CATALOGS) {
		const errors = await validateCatalog(catalog, codex);
		allErrors.push(...errors.map((error) => `${catalog.name}: ${error}`));
		const reportPath = `${REPORT.replace(/\.csv$/, `-${catalog.name}.csv`)}`;
		const lines = (await readFile(reportPath, "utf8")).trimEnd().split("\n");
		allRows.push(...lines.slice(1));
	}
	await writeFile(REPORT, `${allRows.join("\n")}\n`);
	if (allErrors.length > 0) {
		console.error(`Unit mapping audit failed (${allErrors.length}):`);
		for (const error of allErrors.slice(0, 80)) console.error(`- ${error}`);
		process.exit(1);
	}
	console.log(
		`Unit mapping audit passed: ${allRows.length - 1} actors, complete 128px atlases, valid walk/attack/portrait rows, and full Codex coverage.`,
	);
}
