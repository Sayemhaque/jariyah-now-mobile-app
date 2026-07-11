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
