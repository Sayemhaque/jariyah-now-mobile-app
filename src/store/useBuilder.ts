import { create } from 'zustand';
import { Ayah, ExportItem, ReelStyle, Screen } from '../lib/types';

interface BuilderState {
  screen: Screen;
  surah: number;
  surahName: string;
  from: number;
  to: number;
  maxAyahs: number;
  reciterId: number;
  reciterSlug: string;
  reciterName: string;
  style: ReelStyle;
  ayahs: Ayah[];
  loading: boolean;
  error?: string;
  jobId?: string;
  progress: number;
  exports: ExportItem[];
  go: (screen: Screen) => void;
  setSurah: (number: number, name: string, max: number) => void;
  setRange: (from: number, to: number) => void;
  setReciter: (id: number, slug: string, name: string) => void;
  setStyle: (style: ReelStyle) => void;
  setAyahs: (ayahs: Ayah[]) => void;
  setLoading: (loading: boolean) => void;
  setError: (error?: string) => void;
  setRender: (jobId: string, progress?: number) => void;
  updateProgress: (progress: number) => void;
  addExport: (item: ExportItem) => void;
}

export const useBuilder = create<BuilderState>((set) => ({
  screen: 'home', surah: 36, surahName: 'Ya-Sin', from: 1, to: 5, maxAyahs: 83,
  reciterId: 7, reciterSlug: 'ar.alafasy', reciterName: 'Mishary Rashid Alafasy', style: 'Minimal',
  ayahs: [], loading: false, progress: 0,
  exports: [{ id: 'demo', title: 'Ash-Sharh 5–6', meta: '0:21 • Pickthall', status: 'ready' }],
  go: (screen) => set({ screen, error: undefined }),
  setSurah: (surah, surahName, maxAyahs) => set({ surah, surahName, maxAyahs, from: 1, to: Math.min(5, maxAyahs) }),
  setRange: (from, to) => set({ from, to }),
  setReciter: (reciterId, reciterSlug, reciterName) => set({ reciterId, reciterSlug, reciterName }),
  setStyle: (style) => set({ style }), setAyahs: (ayahs) => set({ ayahs }),
  setLoading: (loading) => set({ loading }), setError: (error) => set({ error }),
  setRender: (jobId, progress = 0) => set({ jobId, progress }), updateProgress: (progress) => set({ progress }),
  addExport: (item) => set((state) => ({ exports: [item, ...state.exports] })),
}));
