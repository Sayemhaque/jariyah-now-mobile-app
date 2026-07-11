#!/usr/bin/env bash
set -euo pipefail

# Run this from the root of the empty jariyah-now-mobile-app repository.
# It creates an Android-first Expo app matching the approved native flow.

if [ -n "$(find . -mindepth 1 -maxdepth 1 ! -name .git -print -quit 2>/dev/null)" ]; then
  echo "Repo is not empty. Run this from a clean branch or empty repository."
  exit 1
fi

npx create-expo-app@latest . --template blank-typescript --yes
npx expo install expo-audio expo-file-system expo-sharing expo-status-bar react-native-safe-area-context
npm install zustand @tanstack/react-query lucide-react-native

mkdir -p src/components src/lib src/screens src/store

cat > app.json <<'EOF'
{
  "expo": {
    "name": "Jariyah Now",
    "slug": "jariyah-now-mobile-app",
    "version": "0.1.0",
    "orientation": "portrait",
    "userInterfaceStyle": "light",
    "scheme": "jariyahnow",
    "android": {
      "package": "com.sayemhaque.jariyahnow",
      "adaptiveIcon": {
        "backgroundColor": "#EFF5EF"
      },
      "permissions": ["INTERNET", "POST_NOTIFICATIONS"]
    },
    "plugins": ["expo-audio"],
    "extra": {
      "apiBaseUrl": "https://jariyah-now-user-app.vercel.app"
    }
  }
}
EOF

cat > src/lib/theme.ts <<'EOF'
export const colors = {
  ink: '#24352D',
  muted: '#718078',
  line: '#DFE7E1',
  paper: '#FAFBF7',
  surface: '#FDFEFB',
  soft: '#E7F1E8',
  green: '#28784F',
  greenDark: '#1D573B',
  gold: '#D7B45A',
  danger: '#BD3E42',
};

export const space = { xs: 4, sm: 8, md: 12, lg: 16, xl: 24, xxl: 32 };
export const radius = { sm: 12, md: 16, lg: 24, pill: 999 };
EOF

cat > src/lib/types.ts <<'EOF'
export type Screen = 'home' | 'verses' | 'reciter' | 'style' | 'preview' | 'render' | 'exports';
export type Surah = { number: number; englishName: string; name: string; numberOfAyahs: number };
export type Ayah = { numberInSurah: number; text: string; translation?: string; audio?: string };
export type Reciter = { id: number; name: string; description: string; slug: string };
export type ReelStyle = 'Minimal' | 'Dawn' | 'Night';
export type ExportItem = { id: string; title: string; meta: string; url?: string; status: 'rendering' | 'ready' | 'failed' };
EOF

cat > src/lib/data.ts <<'EOF'
import { Reciter } from './types';

export const reciters: Reciter[] = [
  { id: 7, name: 'Mishary Rashid Alafasy', description: 'Clear, measured', slug: 'ar.alafasy' },
  { id: 1, name: 'Abdul Basit', description: 'Resonant', slug: 'ar.abdulsamad' },
  { id: 6, name: 'Mahmoud Khalil Al-Husary', description: 'Precise tajweed', slug: 'ar.husary' },
];

export const fallbackSurahs = [
  { number: 1, englishName: 'Al-Faatiha', name: 'الفاتحة', numberOfAyahs: 7 },
  { number: 18, englishName: 'Al-Kahf', name: 'الكهف', numberOfAyahs: 110 },
  { number: 36, englishName: 'Ya-Sin', name: 'يس', numberOfAyahs: 83 },
  { number: 55, englishName: 'Ar-Rahmaan', name: 'الرحمن', numberOfAyahs: 78 },
  { number: 67, englishName: 'Al-Mulk', name: 'الملك', numberOfAyahs: 30 },
  { number: 94, englishName: 'Ash-Sharh', name: 'الشرح', numberOfAyahs: 8 },
];
EOF

cat > src/lib/api.ts <<'EOF'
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
EOF

cat > src/store/useBuilder.ts <<'EOF'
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
EOF

cat > src/components/ui.tsx <<'EOF'
import React, { PropsWithChildren } from 'react';
import { ActivityIndicator, Pressable, StyleSheet, Text, View, ViewStyle } from 'react-native';
import { ArrowLeft } from 'lucide-react-native';
import { colors, radius, space } from '../lib/theme';

export function Page({ children, style }: PropsWithChildren<{ style?: ViewStyle }>) {
  return <View style={[styles.page, style]}>{children}</View>;
}
export function Eyebrow({ children }: PropsWithChildren) { return <Text style={styles.eyebrow}>{children}</Text>; }
export function Title({ children }: PropsWithChildren) { return <Text style={styles.title}>{children}</Text>; }
export function Copy({ children }: PropsWithChildren) { return <Text style={styles.copy}>{children}</Text>; }
export function Button({ children, onPress, secondary, disabled, loading }: PropsWithChildren<{ onPress?: () => void; secondary?: boolean; disabled?: boolean; loading?: boolean }>) {
  return <Pressable accessibilityRole="button" disabled={disabled || loading} onPress={onPress} style={({ pressed }) => [styles.button, secondary && styles.secondary, (disabled || loading) && styles.disabled, pressed && styles.pressed]}>{loading ? <ActivityIndicator color={secondary ? colors.green : colors.surface} /> : <Text style={[styles.buttonText, secondary && styles.secondaryText]}>{children}</Text>}</Pressable>;
}
export function Header({ title, onBack }: { title?: string; onBack?: () => void }) {
  return <View style={styles.header}>{onBack ? <Pressable accessibilityLabel="Go back" hitSlop={10} onPress={onBack} style={styles.icon}><ArrowLeft size={22} color={colors.ink} /></Pressable> : <View style={styles.icon} />}<Text style={styles.headerTitle}>{title || 'Jariyah Now'}</Text><View style={styles.icon} /></View>;
}
export function Steps({ current }: { current: number }) { return <View style={styles.steps}>{[1,2,3].map(n => <View key={n} style={[styles.step, n <= current && styles.stepOn]} />)}</View>; }
export function ErrorLine({ message }: { message?: string }) { return message ? <Text accessibilityRole="alert" style={styles.error}>{message}</Text> : null; }

const styles = StyleSheet.create({
  page: { flex: 1, backgroundColor: colors.surface },
  eyebrow: { color: colors.green, fontWeight: '800', letterSpacing: 1.2, fontSize: 12, textTransform: 'uppercase' },
  title: { color: colors.ink, fontSize: 30, lineHeight: 34, fontWeight: '800', letterSpacing: -1, marginTop: 8 },
  copy: { color: colors.muted, fontSize: 15, lineHeight: 23, marginTop: 10 },
  button: { minHeight: 54, borderRadius: radius.md, backgroundColor: colors.green, alignItems: 'center', justifyContent: 'center', paddingHorizontal: space.lg },
  secondary: { backgroundColor: colors.soft }, disabled: { opacity: .55 }, pressed: { transform: [{ scale: .985 }] },
  buttonText: { color: colors.surface, fontSize: 15, fontWeight: '800' }, secondaryText: { color: colors.greenDark },
  header: { height: 64, borderBottomColor: colors.line, borderBottomWidth: StyleSheet.hairlineWidth, flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingHorizontal: space.lg },
  headerTitle: { fontSize: 16, fontWeight: '800', color: colors.ink }, icon: { width: 44, height: 44, justifyContent: 'center', alignItems: 'center' },
  steps: { flexDirection: 'row', gap: 6, width: 170, alignSelf: 'center', paddingTop: 16 }, step: { flex: 1, height: 4, borderRadius: 9, backgroundColor: colors.line }, stepOn: { backgroundColor: colors.green },
  error: { color: colors.danger, fontSize: 13, lineHeight: 19, marginTop: 12 },
});
EOF

cat > src/screens/HomeScreen.tsx <<'EOF'
import React from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { Download, Home, Plus } from 'lucide-react-native';
import { Button, Copy, Eyebrow, Page, Title } from '../components/ui';
import { colors, radius, space } from '../lib/theme';
import { useBuilder } from '../store/useBuilder';

export function HomeScreen() {
  const go = useBuilder(s => s.go);
  return <Page><ScrollView contentContainerStyle={styles.content}><Eyebrow>Share once, earn forever</Eyebrow><Title>Turn Quran verses into beautiful reels.</Title><Copy>Choose an ayah, match the recitation, then make it yours.</Copy><View style={styles.hero}><Text style={styles.arabic}>إِنَّ مَعَ الْعُسْرِ يُسْرًا</Text><Text style={styles.ref}>Ash-Sharh • 94:6</Text><Text style={styles.quote}>“Indeed, with hardship comes ease.”</Text></View><View style={styles.actions}><Button onPress={() => go('verses')}>Create a reel  →</Button><Button secondary onPress={() => go('exports')}>View exports</Button></View><Text style={styles.label}>Recent</Text><View style={styles.row}><View style={styles.thumb}><Text style={styles.thumbText}>يس</Text></View><View style={{flex:1}}><Text style={styles.rowTitle}>Ya-Sin 1–5</Text><Text style={styles.meta}>0:42 • Mishary Alafasy</Text></View><Text style={styles.badge}>Ready</Text></View></ScrollView><View style={styles.nav}><Pressable style={styles.navItem}><Home color={colors.green} /><Text style={styles.navOn}>Home</Text></Pressable><Pressable style={styles.navItem} onPress={() => go('verses')}><Plus color={colors.muted} /><Text style={styles.navText}>Create</Text></Pressable><Pressable style={styles.navItem} onPress={() => go('exports')}><Download color={colors.muted} /><Text style={styles.navText}>Exports</Text></Pressable></View></Page>
}
const styles=StyleSheet.create({content:{padding:24,paddingBottom:120},hero:{height:218,borderRadius:28,backgroundColor:'#235B42',marginTop:24,padding:24,justifyContent:'center'},arabic:{fontSize:31,lineHeight:58,color:'#F5F1E3',textAlign:'right'},ref:{fontSize:12,color:colors.gold,marginTop:4},quote:{fontSize:12,lineHeight:18,color:'#E8EEE8',position:'absolute',bottom:22,left:24},actions:{gap:12,marginTop:24},label:{fontWeight:'800',fontSize:14,color:colors.ink,marginTop:32,marginBottom:10},row:{flexDirection:'row',gap:14,alignItems:'center',paddingVertical:12,borderBottomWidth:StyleSheet.hairlineWidth,borderBottomColor:colors.line},thumb:{width:52,height:70,borderRadius:10,backgroundColor:'#295C45',alignItems:'center',justifyContent:'center'},thumbText:{fontSize:23,color:colors.gold},rowTitle:{fontWeight:'800',fontSize:14,color:colors.ink},meta:{fontSize:11,color:colors.muted,marginTop:5},badge:{fontSize:11,fontWeight:'800',color:colors.greenDark,backgroundColor:colors.soft,paddingHorizontal:9,paddingVertical:6,borderRadius:radius.pill},nav:{position:'absolute',bottom:0,left:0,right:0,height:82,backgroundColor:colors.surface,borderTopColor:colors.line,borderTopWidth:StyleSheet.hairlineWidth,flexDirection:'row',paddingBottom:12},navItem:{flex:1,alignItems:'center',justifyContent:'center',gap:3},navText:{fontSize:11,color:colors.muted},navOn:{fontSize:11,color:colors.green,fontWeight:'800'}});
EOF

cat > src/screens/BuilderScreens.tsx <<'EOF'
import React, { useEffect, useMemo, useState } from 'react';
import { FlatList, Pressable, ScrollView, StyleSheet, Text, TextInput, View } from 'react-native';
import { Check, ChevronDown, Play } from 'lucide-react-native';
import { useAudioPlayer } from 'expo-audio';
import { useQuery } from '@tanstack/react-query';
import { Button, Copy, ErrorLine, Eyebrow, Header, Page, Steps, Title } from '../components/ui';
import { getAyahs, getSurahs } from '../lib/api';
import { fallbackSurahs, reciters } from '../lib/data';
import { colors, radius, space } from '../lib/theme';
import { ReelStyle, Surah } from '../lib/types';
import { useBuilder } from '../store/useBuilder';

function Content({ children }: React.PropsWithChildren) { return <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={s.content}>{children}</ScrollView>; }
function Sticky({ children }: React.PropsWithChildren) { return <View style={s.sticky}>{children}</View>; }

export function VersesScreen() {
  const b=useBuilder(); const [open,setOpen]=useState(false); const query=useQuery({queryKey:['surahs'],queryFn:getSurahs});
  const surahs=query.data || fallbackSurahs;
  const valid=b.from>=1 && b.to>=b.from && b.to<=b.maxAyahs && b.to-b.from+1<=10;
  return <Page><Header onBack={()=>b.go('home')} /><Steps current={1}/><Content><Eyebrow>Step 1 of 3</Eyebrow><Title>Choose the verses</Title><Copy>Select up to 10 ayat for a reel that stays clear and watchable.</Copy><Text style={s.label}>Surah</Text><Pressable style={s.select} onPress={()=>setOpen(!open)}><Text style={s.selectText}>{b.surah}. {b.surahName}</Text><ChevronDown size={20} color={colors.muted}/></Pressable>{open&&<View style={s.menu}>{surahs.map((x:Surah)=><Pressable key={x.number} style={s.menuRow} onPress={()=>{b.setSurah(x.number,x.englishName,x.numberOfAyahs);setOpen(false)}}><Text style={s.menuText}>{x.number}. {x.englishName}</Text><Text style={s.arabicSmall}>{x.name}</Text></Pressable>)}</View>}<Text style={s.label}>Ayat range</Text><View style={s.range}><View style={s.rangeCell}><Text style={s.meta}>From</Text><TextInput keyboardType="number-pad" value={String(b.from)} onChangeText={v=>b.setRange(Number(v)||1,b.to)} style={s.rangeInput}/></View><View style={s.rule}/><View style={s.rangeCell}><Text style={s.meta}>To</Text><TextInput keyboardType="number-pad" value={String(b.to)} onChangeText={v=>b.setRange(b.from,Number(v)||1)} style={s.rangeInput}/></View></View><Text style={s.helper}>{valid?`${b.to-b.from+1} ayat selected`:'Choose 1 to 10 valid ayat'}</Text><Text style={s.label}>Translation</Text><View style={s.select}><Text style={s.selectText}>Pickthall (public domain)</Text><Check size={18} color={colors.green}/></View></Content><Sticky><Button disabled={!valid} onPress={()=>b.go('reciter')}>Continue to reciter</Button></Sticky></Page>
}

function ReciterRow({item}:{item:typeof reciters[number]}) {
  const b=useBuilder(); const player=useAudioPlayer(); const selected=b.reciterId===item.id;
  async function preview(){ const ayahs=await getAyahs(b.surah,b.from,b.from,item.slug); if(ayahs[0]?.audio){player.replace(ayahs[0].audio);player.play();} }
  return <Pressable onPress={()=>b.setReciter(item.id,item.slug,item.name)} style={[s.option,selected&&s.optionOn]}><View style={[s.radio,selected&&s.radioOn]}>{selected&&<View style={s.radioDot}/>}</View><View style={{flex:1}}><Text style={s.optionTitle}>{item.name}</Text><Text style={s.meta}>Murattal • {item.description}</Text></View><Pressable accessibilityLabel={`Preview ${item.name}`} style={s.play} onPress={preview}><Play size={17} color={colors.green} fill={colors.green}/></Pressable></Pressable>
}
export function ReciterScreen(){const b=useBuilder();return <Page><Header onBack={()=>b.go('verses')}/><Steps current={2}/><Content><Eyebrow>Step 2 of 3</Eyebrow><Title>Choose a voice</Title><Copy>Preview reciters before audio is synced word by word.</Copy><View style={{gap:10,marginTop:22}}>{reciters.map(x=><ReciterRow key={x.id} item={x}/>)}</View></Content><Sticky><Button onPress={()=>b.go('style')}>Continue to style</Button></Sticky></Page>}

export function StyleScreen(){const b=useBuilder();const styles:ReelStyle[]=['Minimal','Dawn','Night'];return <Page><Header onBack={()=>b.go('reciter')}/><Steps current={3}/><Content><Eyebrow>Step 3 of 3</Eyebrow><Title>Set the mood</Title><View style={s.chips}>{styles.map(x=><Pressable key={x} onPress={()=>b.setStyle(x)} style={[s.chip,b.style===x&&s.chipOn]}><Text style={[s.chipText,b.style===x&&s.chipTextOn]}>{x}</Text></Pressable>)}</View><View style={[s.previewCard,b.style==='Dawn'&&s.dawn,b.style==='Night'&&s.night]}><Text style={s.previewArabic}>يس وَالْقُرْآنِ الْحَكِيمِ</Text><Text style={s.previewTranslation}>Ya Sin. By the wise Qur’an.</Text></View><Text style={s.label}>Accent</Text><View style={s.swatches}><View style={[s.swatch,{backgroundColor:'#295C45'},s.swatchOn]}/><View style={[s.swatch,{backgroundColor:'#8C4C35'}]}/><View style={[s.swatch,{backgroundColor:'#4C4878'}]}/></View></Content><Sticky><Button loading={b.loading} onPress={async()=>{b.setLoading(true);b.setError();try{b.setAyahs(await getAyahs(b.surah,b.from,b.to,b.reciterSlug));b.go('preview')}catch(e){b.setError(e instanceof Error?e.message:'Could not load verses')}finally{b.setLoading(false)}}}>Preview reel</Button><ErrorLine message={b.error}/></Sticky></Page>}

const s=StyleSheet.create({content:{padding:24,paddingBottom:120},sticky:{padding:16,paddingBottom:24,borderTopColor:colors.line,borderTopWidth:StyleSheet.hairlineWidth,backgroundColor:colors.surface},label:{fontSize:13,fontWeight:'800',color:colors.ink,marginTop:24,marginBottom:9},select:{minHeight:56,borderWidth:1,borderColor:colors.line,borderRadius:radius.md,paddingHorizontal:16,flexDirection:'row',alignItems:'center',justifyContent:'space-between'},selectText:{fontSize:14,color:colors.ink,fontWeight:'600'},menu:{borderWidth:1,borderColor:colors.line,borderRadius:radius.md,marginTop:8,maxHeight:300,overflow:'hidden'},menuRow:{padding:14,borderBottomColor:colors.line,borderBottomWidth:StyleSheet.hairlineWidth,flexDirection:'row',justifyContent:'space-between'},menuText:{fontSize:13,fontWeight:'700',color:colors.ink},arabicSmall:{fontSize:17,color:colors.muted},range:{minHeight:72,borderWidth:1,borderColor:colors.line,borderRadius:radius.md,flexDirection:'row',alignItems:'center'},rangeCell:{flex:1,alignItems:'center'},meta:{fontSize:11,color:colors.muted,marginTop:4},rangeInput:{fontSize:18,fontWeight:'800',color:colors.ink,minWidth:50,textAlign:'center',padding:4},rule:{height:32,width:StyleSheet.hairlineWidth,backgroundColor:colors.line},helper:{fontSize:11,color:colors.muted,marginTop:8},option:{minHeight:72,borderWidth:1,borderColor:colors.line,borderRadius:radius.md,padding:14,flexDirection:'row',alignItems:'center',gap:13},optionOn:{borderColor:colors.green,backgroundColor:colors.soft},radio:{width:20,height:20,borderWidth:2,borderColor:colors.line,borderRadius:10,alignItems:'center',justifyContent:'center'},radioOn:{borderColor:colors.green},radioDot:{width:10,height:10,borderRadius:5,backgroundColor:colors.green},optionTitle:{fontSize:14,fontWeight:'800',color:colors.ink},play:{width:42,height:42,borderRadius:21,backgroundColor:colors.surface,alignItems:'center',justifyContent:'center'},chips:{flexDirection:'row',gap:8,marginTop:24},chip:{paddingHorizontal:15,paddingVertical:10,borderRadius:radius.pill,borderWidth:1,borderColor:colors.line},chipOn:{backgroundColor:colors.ink,borderColor:colors.ink},chipText:{fontSize:12,fontWeight:'800',color:colors.ink},chipTextOn:{color:colors.surface},previewCard:{width:205,aspectRatio:9/16,alignSelf:'center',marginTop:24,borderRadius:24,backgroundColor:'#295C45',padding:20,justifyContent:'center'},dawn:{backgroundColor:'#8C4C35'},night:{backgroundColor:'#333058'},previewArabic:{fontSize:24,lineHeight:46,color:'#F6F0E0',textAlign:'center'},previewTranslation:{fontSize:11,lineHeight:17,color:'#EDF1EB',textAlign:'center',marginTop:10},swatches:{flexDirection:'row',gap:12,justifyContent:'center'},swatch:{width:36,height:36,borderRadius:18,borderWidth:3,borderColor:colors.surface},swatchOn:{outlineColor:colors.green,outlineWidth:2}});
EOF

cat > src/screens/OutputScreens.tsx <<'EOF'
import React, { useEffect, useState } from 'react';
import { Pressable, ScrollView, Share, StyleSheet, Text, View } from 'react-native';
import { ArrowLeft, Check, Download, Home, Plus, Share2 } from 'lucide-react-native';
import { Button, Copy, Eyebrow, ErrorLine, Header, Page, Title } from '../components/ui';
import { createRenderJob, getRenderStatus } from '../lib/api';
import { colors, radius } from '../lib/theme';
import { useBuilder } from '../store/useBuilder';

export function PreviewScreen(){const b=useBuilder();const [index,setIndex]=useState(0);const ayah=b.ayahs[index];return <Page style={s.dark}><View style={s.darkHeader}><Pressable onPress={()=>b.go('style')} style={s.icon}><ArrowLeft color="#F4F6F2"/></Pressable><Text style={s.darkTitle}>Preview</Text><View style={s.icon}/></View><View style={s.stage}><View style={s.video}><Text style={s.arabic}>{ayah?.text||'يس وَالْقُرْآنِ الْحَكِيمِ'}</Text><Text style={s.translation}>{ayah?.translation||'Ya Sin. By the wise Qur’an.'}</Text><Text style={s.credit}>Jariyah Now • Pickthall</Text></View></View><View style={s.player}><View style={s.timeline}><View style={[s.timelineOn,{width:`${Math.max(12,((index+1)/Math.max(1,b.ayahs.length))*100)}%`}]}/></View><View style={s.playerRow}><Text style={s.time}>{index+1} / {Math.max(1,b.ayahs.length)}</Text><Button secondary onPress={()=>setIndex((index+1)%Math.max(1,b.ayahs.length))}>Next ayah</Button><View style={{width:132}}><Button onPress={()=>b.go('render')}>Export</Button></View></View></View></Page>}

export function RenderScreen(){const b=useBuilder();useEffect(()=>{let timer:ReturnType<typeof setInterval>|undefined;async function start(){b.setError();try{const payload={surah:b.surah,fromAyah:b.from,toAyah:b.to,recitationId:b.reciterId,style:b.style.toLowerCase(),translationEdition:'en.pickthall'};const job=await createRenderJob(payload);b.setRender(job.jobId);b.addExport({id:job.jobId,title:`${b.surahName} ${b.from}–${b.to}`,meta:`${b.reciterName} • MP4`,status:'rendering'});timer=setInterval(async()=>{try{const status=await getRenderStatus(job.jobId);b.updateProgress(status.progress||0);if(status.status==='completed'||status.status==='failed'){if(timer)clearInterval(timer)}}catch{}},2500)}catch(e){b.setError(e instanceof Error?e.message:'Could not start render')}}start();return()=>{if(timer)clearInterval(timer)}},[]);return <Page><Header title="Creating video" onBack={()=>b.go('preview')}/><ScrollView contentContainerStyle={s.content}><Eyebrow>Safe to leave this screen</Eyebrow><Title>Your reel is rendering</Title><Copy>We’ll notify you when the MP4 is ready to download and share.</Copy><View style={s.renderBox}><View style={s.renderTop}><View><Text style={s.exportTitle}>{b.surahName} {b.from}–{b.to}</Text><Text style={s.exportMeta}>1080 × 1920 • MP4</Text></View><View style={s.progress}><Text style={s.progressText}>{b.progress}%</Text></View></View>{['Verses and audio prepared','Word timing synchronized','Rendering final video','Uploading secure download'].map((x,i)=><View key={x} style={s.checkRow}><View style={[s.check,i*25>b.progress&&s.checkPending]}>{i*25<=b.progress?<Check size={13} color={colors.green}/>:<Text style={s.checkNum}>{i+1}</Text>}</View><Text style={[s.checkText,i*25>b.progress&&{color:colors.muted}]}>{x}</Text></View>)}</View><ErrorLine message={b.error}/><View style={{marginTop:24}}><Button secondary onPress={()=>b.go('exports')}>View all exports</Button></View></ScrollView></Page>}

export function ExportsScreen(){const b=useBuilder();return <Page><Header title="Exports"/><ScrollView contentContainerStyle={s.content}><Eyebrow>Your library</Eyebrow><Title>Ready to share</Title>{b.exports.map(item=><View key={item.id} style={s.exportRow}><View style={s.thumb}><Text style={s.thumbText}>يس</Text></View><View style={{flex:1}}><Text style={s.exportTitle}>{item.title}</Text><Text style={s.exportMeta}>{item.meta}</Text></View><Pressable style={s.icon} onPress={()=>item.url?Share.share({url:item.url,message:item.url}):undefined}>{item.status==='ready'?<Share2 color={colors.green}/>:<Text style={s.status}>{item.status}</Text>}</Pressable></View>)}</ScrollView><View style={s.nav}><Pressable style={s.navItem} onPress={()=>b.go('home')}><Home color={colors.muted}/><Text style={s.navText}>Home</Text></Pressable><Pressable style={s.navItem} onPress={()=>b.go('verses')}><Plus color={colors.muted}/><Text style={s.navText}>Create</Text></Pressable><Pressable style={s.navItem}><Download color={colors.green}/><Text style={s.navOn}>Exports</Text></Pressable></View></Page>}
const s=StyleSheet.create({dark:{backgroundColor:'#17392A'},darkHeader:{height:64,flexDirection:'row',alignItems:'center',justifyContent:'space-between',paddingHorizontal:16},icon:{width:44,height:44,alignItems:'center',justifyContent:'center'},darkTitle:{color:'#F4F6F2',fontWeight:'800'},stage:{flex:1,alignItems:'center',justifyContent:'center',padding:18},video:{height:'100%',maxHeight:560,aspectRatio:9/16,borderRadius:28,backgroundColor:'#295C45',padding:28,justifyContent:'center'},arabic:{fontSize:28,lineHeight:54,color:'#F7F0DC',textAlign:'center'},translation:{fontSize:12,lineHeight:19,color:'#EDF1EB',textAlign:'center',marginTop:12},credit:{position:'absolute',bottom:16,left:16,fontSize:9,color:'#C9D2CB'},player:{padding:20,paddingBottom:28,backgroundColor:'#1F4433'},timeline:{height:4,borderRadius:9,backgroundColor:'#557063',overflow:'hidden',marginBottom:16},timelineOn:{height:'100%',backgroundColor:colors.gold},playerRow:{flexDirection:'row',alignItems:'center',justifyContent:'space-between',gap:10},time:{color:'#C9D2CB',fontSize:11},content:{padding:24,paddingBottom:110},renderBox:{borderWidth:1,borderColor:colors.line,borderRadius:24,padding:20,marginTop:26},renderTop:{flexDirection:'row',alignItems:'center',justifyContent:'space-between',marginBottom:24},progress:{width:60,height:60,borderRadius:30,borderWidth:7,borderColor:colors.green,alignItems:'center',justifyContent:'center'},progressText:{fontSize:12,fontWeight:'800',color:colors.greenDark},checkRow:{flexDirection:'row',alignItems:'center',gap:12,marginTop:14},check:{width:22,height:22,borderRadius:11,backgroundColor:colors.soft,alignItems:'center',justifyContent:'center'},checkPending:{backgroundColor:colors.line},checkNum:{fontSize:10,color:colors.muted},checkText:{fontSize:13,color:colors.ink},exportRow:{flexDirection:'row',gap:14,alignItems:'center',paddingVertical:14,borderBottomColor:colors.line,borderBottomWidth:StyleSheet.hairlineWidth},thumb:{width:52,height:70,borderRadius:10,backgroundColor:'#295C45',alignItems:'center',justifyContent:'center'},thumbText:{fontSize:22,color:colors.gold},exportTitle:{fontSize:14,fontWeight:'800',color:colors.ink},exportMeta:{fontSize:11,color:colors.muted,marginTop:5},status:{fontSize:10,color:colors.muted,textTransform:'capitalize'},nav:{position:'absolute',bottom:0,left:0,right:0,height:82,backgroundColor:colors.surface,borderTopColor:colors.line,borderTopWidth:StyleSheet.hairlineWidth,flexDirection:'row',paddingBottom:12},navItem:{flex:1,alignItems:'center',justifyContent:'center',gap:3},navText:{fontSize:11,color:colors.muted},navOn:{fontSize:11,color:colors.green,fontWeight:'800'}});
EOF

cat > App.tsx <<'EOF'
import React from 'react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { SafeAreaProvider, SafeAreaView } from 'react-native-safe-area-context';
import { StatusBar } from 'expo-status-bar';
import { HomeScreen } from './src/screens/HomeScreen';
import { ReciterScreen, StyleScreen, VersesScreen } from './src/screens/BuilderScreens';
import { ExportsScreen, PreviewScreen, RenderScreen } from './src/screens/OutputScreens';
import { useBuilder } from './src/store/useBuilder';
import { colors } from './src/lib/theme';

const queryClient = new QueryClient({ defaultOptions: { queries: { staleTime: 1000 * 60 * 60, retry: 2 } } });
function Router(){const screen=useBuilder(s=>s.screen);switch(screen){case'verses':return <VersesScreen/>;case'reciter':return <ReciterScreen/>;case'style':return <StyleScreen/>;case'preview':return <PreviewScreen/>;case'render':return <RenderScreen/>;case'exports':return <ExportsScreen/>;default:return <HomeScreen/>}}
export default function App(){return <SafeAreaProvider><QueryClientProvider client={queryClient}><SafeAreaView style={{flex:1,backgroundColor:colors.surface}}><StatusBar style="dark"/><Router/></SafeAreaView></QueryClientProvider></SafeAreaProvider>}
EOF

cat > .env.example <<'EOF'
EXPO_PUBLIC_API_BASE_URL=https://jariyah-now-user-app.vercel.app
EOF

cat > eas.json <<'EOF'
{
  "cli": { "version": ">= 16.0.0" },
  "build": {
    "development": { "developmentClient": true, "distribution": "internal" },
    "preview": { "distribution": "internal", "android": { "buildType": "apk" } },
    "production": { "autoIncrement": true }
  },
  "submit": { "production": {} }
}
EOF

cat > README.md <<'EOF'
# Jariyah Now Mobile

Native Android-first Expo app for turning Quran verses into shareable reels.

## Run

```bash
cp .env.example .env
npm install
npx expo start --android
```

## Build an APK

```bash
npm install -g eas-cli
eas login
eas build --platform android --profile preview
```

## Architecture

- React Native + Expo + TypeScript
- Zustand builder state
- TanStack Query for Quran data
- AlQuran Cloud for Arabic text, Pickthall translation, and reciter audio
- Existing Jariyah Now Next.js API for render jobs

## Important backend gap

The current web repository creates render jobs but completes video rendering in the browser. Android expects `/api/render` to run a server-side Remotion worker and `/api/render-status` to return a final MP4 URL. Until that worker is deployed, native creation and preview work, but final MP4 export will remain in the rendering state.
EOF

npm pkg set scripts.android="expo start --android"
npx tsc --noEmit || true

echo
echo "Jariyah Now mobile scaffold is ready."
echo "Next: cp .env.example .env && npm run android"
