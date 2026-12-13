import type { Lang } from "../i18n";

/**
 * Release notes can hold one section per language, each opened by a marker line:
 *
 *   [tr]
 *   Sunucu adresleri güncellendi.
 *   [en]
 *   Server addresses updated.
 *
 * Returns the section for `lang`, else the first section, else the whole text when there are no markers.
 */
export function releaseNotesFor(notes: string, lang: Lang): string {
  const sections = new Map<string, string[]>();
  let current: string[] | null = null;
  for (const line of notes.split(/\r?\n/)) {
    const marker = /^\s*\[(en|tr)\]\s*$/i.exec(line);
    if (marker) {
      current = [];
      sections.set((marker[1] ?? "").toLowerCase(), current);
    } else if (current) {
      current.push(line);
    }
  }
  if (sections.size === 0) return notes.trim();
  const pick = sections.get(lang) ?? sections.values().next().value ?? [];
  return pick.join("\n").trim();
}
