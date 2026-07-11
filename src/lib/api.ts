import { Ayah, Surah } from './types';

const QURAN = 'https://api.alquran.cloud/v1';
export const API_BASE_URL = process.env.EXPO_PUBLIC_API_BASE_URL || 'https://jariyah-now-user-app.vercel.app';

async function json<T>(url: string, init?: RequestInit): Promise<T> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 12000);
  try {
    const response = await fetch(url, { ...init, signal: controller.signal });
    if (!response.ok) throw new Error(`Request failed: ${response.status}`);
    return await response.json();
  } finally {
    clearTimeout(timeout);
  }
}

export async function getSurahs(): Promise<Surah[]> {
  const payload = await json<{ data: Surah[] }>(`${QURAN}/surah`);
  return payload.data;
}

export async function getAyahs(surah: number, from: number, to: number, reciter: string): Promise<Ayah[]> {
  const [arabic, translation, audio] = await Promise.all([
    json<any>(`${QURAN}/surah/${surah}/quran-uthmani`),
    json<any>(`${QURAN}/surah/${surah}/en.pickthall`),
    json<any>(`${QURAN}/surah/${surah}/${reciter}`),
  ]);
  return arabic.data.ayahs.slice(from - 1, to).map((ayah: any, index: number) => ({
    numberInSurah: ayah.numberInSurah,
    text: ayah.text,
    translation: translation.data.ayahs[from - 1 + index]?.text,
    audio: audio.data.ayahs[from - 1 + index]?.audio,
  }));
}

export async function createRenderJob(input: object) {
  return json<{ jobId: string }>(`${API_BASE_URL}/api/render`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'Idempotency-Key': `${Date.now()}` },
    body: JSON.stringify(input),
  });
}

export async function getRenderStatus(jobId: string) {
  return json<{ status: string; progress: number; downloadUrl?: string; error?: string }>(
    `${API_BASE_URL}/api/render-status?jobId=${encodeURIComponent(jobId)}`,
  );
}
