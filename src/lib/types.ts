export type Screen = 'home' | 'verses' | 'reciter' | 'style' | 'preview' | 'render' | 'exports';
export type Surah = { number: number; englishName: string; name: string; numberOfAyahs: number };
export type Ayah = { numberInSurah: number; text: string; translation?: string; audio?: string };
export type Reciter = { id: number; name: string; description: string; slug: string };
export type ReelStyle = 'Minimal' | 'Dawn' | 'Night';
export type ExportItem = { id: string; title: string; meta: string; url?: string; status: 'rendering' | 'ready' | 'failed' };
