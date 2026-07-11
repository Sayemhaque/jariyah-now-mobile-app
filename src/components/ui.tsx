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
