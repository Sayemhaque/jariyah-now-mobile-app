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
