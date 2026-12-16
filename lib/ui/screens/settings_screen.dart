import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../bootstrap.dart';
import '../../core/auth/permissions.dart';
import '../../data/auth_service.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../app_settings.dart';
import '../theme.dart';
import 'login_screen.dart';
import '../widgets/glass.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppUser>();
    final repo = context.read<AppRepository>();
    final auth = context.read<AuthService>();
    final services = context.read<AppServices>();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Einstellungen', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      GlassCard(
        child: ListTile(
          leading: const Icon(Icons.person),
          title: Text(user.displayName),
          subtitle: Text('${roleLabel(user.role)}${user.email != null ? ' · ${user.email}' : ''}'),
          trailing: TextButton(
            key: const Key('signOut'),
            onPressed: () => auth.signOut(),
            child: const Text('Abmelden'),
          ),
        ),
      ),
      const SizedBox(height: 8),
      const AppearanceCard(),
      const SizedBox(height: 8),
      GlassCard(
        child: ListTile(
          leading: Icon(services.isRemote ? Icons.cloud_done : Icons.cloud_off,
              color: services.isRemote ? AppColors.accent : AppColors.warning),
          title: Text(services.isRemote ? 'Firebase verbunden' : 'Demo-Modus (lokal)'),
          subtitle: Text(services.isRemote
              ? 'Spielstände werden in Echtzeit zwischen allen Geräten synchronisiert.'
              : 'Daten liegen nur auf diesem Gerät. Zum Teilen Firebase konfigurieren (docs/FIREBASE_SETUP.md).'),
        ),
      ),
      const SizedBox(height: 8),
      if (user.playerId != null)
        StreamBuilder<List<PlayerProfile>>(
          stream: repo.watchPlayers(),
          builder: (context, snap) {
            final me = snap.data?.where((p) => p.id == user.playerId).firstOrNull;
            if (me == null) return const SizedBox.shrink();
            return GlassCard(
              child: ListTile(
                leading: const Icon(Icons.adjust),
                title: const Text('Lieblingsdoppel'),
                subtitle: const Text('Wird bei den Checkout-Vorschlägen berücksichtigt.'),
                trailing: DropdownButton<int?>(
                  key: const Key('favoriteDouble'),
                  value: me.favoriteDouble,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('–')),
                    for (var i = 1; i <= 20; i++) DropdownMenuItem(value: i, child: Text('D$i')),
                    const DropdownMenuItem(value: 25, child: Text('Bull')),
                  ],
                  onChanged: (v) => repo.savePlayer(v == null
                      ? me.copyWith(clearFavorite: true)
                      : me.copyWith(favoriteDouble: v)),
                ),
              ),
            );
          },
        ),
      if (!services.isRemote) ...[
        const SizedBox(height: 8),
        GlassCard(
          child: ListTile(
            leading: const Icon(Icons.admin_panel_settings),
            title: const Text('Rolle wechseln (nur Demo)'),
            trailing: DropdownButton<Role>(
              key: const Key('demoRole'),
              value: user.role,
              items: [for (final r in Role.values.reversed) DropdownMenuItem(value: r, child: Text(roleLabel(r)))],
              onChanged: (r) async {
                if (r != null) await auth.signInDemo(user.displayName, r);
              },
            ),
          ),
        ),
      ],
      if (can(user.role, Permission.manageRoles)) ...[
        const SizedBox(height: 16),
        Text('Benutzer & Rollen', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        StreamBuilder<List<AppUser>>(
          stream: repo.watchUsers(),
          builder: (context, snap) => Column(children: [
            for (final u in snap.data ?? const <AppUser>[])
              GlassCard(
                child: ListTile(
                  title: Text(u.displayName),
                  subtitle: Text(u.email ?? u.uid),
                  trailing: DropdownButton<Role>(
                    value: u.role,
                    items: [for (final r in Role.values.reversed) DropdownMenuItem(value: r, child: Text(roleLabel(r)))],
                    onChanged: u.uid == user.uid ? null : (r) => r == null ? null : repo.saveUser(u.copyWith(role: r)),
                  ),
                ),
              ),
          ]),
        ),
      ],
      if (can(user.role, Permission.viewAuditLog)) ...[
        const SizedBox(height: 16),
        Text('Protokoll (Audit-Log)', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        StreamBuilder<List<AuditEntry>>(
          stream: repo.watchAudit(),
          builder: (context, snap) {
            final list = (snap.data ?? const <AuditEntry>[]).take(30).toList();
            if (list.isEmpty) return Text('Keine Einträge.', style: TextStyle(color: AppColors.textDim));
            return GlassCard(
              child: Column(children: [
                for (final e in list)
                  ListTile(
                    dense: true,
                    title: Text(e.action),
                    subtitle: Text('${e.at.toLocal().toString().substring(0, 19)} · ${e.uid}${e.detail.isEmpty ? '' : ' · ${e.detail}'}'),
                  ),
              ]),
            );
          },
        ),
      ],
      const SizedBox(height: 24),
      Text('HSG Wolfen 2000 · Darts – Darts Tournament Manager Pro · Version 0.2.0',
          textAlign: TextAlign.center, style: TextStyle(color: AppColors.textDim)),
    ]);
  }
}


/// Darstellung: Farbthema, Hell/Dunkel, Scoreboard-Layout, Animationen, Live-Ansicht.
class AppearanceCard extends StatelessWidget {
  const AppearanceCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final st = AppSettings.instance;
        return GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.palette_outlined, color: AppColors.accent),
                const SizedBox(width: 8),
                Text('Darstellung', style: Theme.of(context).textTheme.titleMedium),
              ]),
              const SizedBox(height: 16),
              Text('Farbthema', style: TextStyle(color: AppColors.textDim)),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 8, children: [
                for (final p in AppPalette.values)
                  Semantics(
                    label: 'Farbthema ${p.label}',
                    selected: st.palette == p,
                    child: InkWell(
                      key: Key('palette-${p.name}'),
                      borderRadius: BorderRadius.circular(30),
                      onTap: () => st.setPalette(p),
                      child: Container(
                        width: 56,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(children: [
                          AnimatedContainer(
                            duration: st.duration(200),
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: p.accent,
                              border: Border.all(
                                  color: st.palette == p ? AppColors.text : Colors.transparent, width: 3),
                            ),
                            child: st.palette == p
                                ? const Icon(Icons.check, size: 20, color: Colors.black)
                                : null,
                          ),
                          const SizedBox(height: 4),
                          Text(p.label, style: const TextStyle(fontSize: 12)),
                        ]),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 16),
              Text('Stil', style: TextStyle(color: AppColors.textDim)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final style in AppStyle.values)
                  ChoiceChip(
                    key: Key('style-${style.name}'),
                    avatar: Icon(style.icon, size: 18),
                    label: Text(style == AppStyle.club ? 'Verein (HSG)' : style.label),
                    selected: st.style == style,
                    onSelected: (_) => st.setStyle(style),
                  ),
              ]),
              if (st.club)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Im Vereinsdesign gelten die Farben der HSG Wolfen 2000 (Navy/Gelb); '
                      'das Farbthema wirkt nur bei „Standard“ und „Glas“.',
                      style: TextStyle(color: AppColors.textDim, fontSize: 12)),
                ),
              const SizedBox(height: 16),
              Text('Helligkeit', style: TextStyle(color: AppColors.textDim)),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                key: const Key('themeMode'),
                segments: const [
                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto), label: Text('System')),
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode), label: Text('Hell')),
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode), label: Text('Dunkel')),
                ],
                selected: {st.themeMode},
                onSelectionChanged: (v) => st.setThemeMode(v.first),
              ),
              const SizedBox(height: 16),
              Text('Scoreboard-Layout', style: TextStyle(color: AppColors.textDim)),
              const SizedBox(height: 8),
              Wrap(
                key: const Key('scoreLayout'),
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final l in ScoreLayout.values)
                    ChoiceChip(
                      key: Key('layout-${l.name}'),
                      avatar: Icon(l.icon, size: 18),
                      label: Text(l.label),
                      selected: st.layout == l,
                      onSelected: (_) => st.setLayout(l),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const Key('liveGrid'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Live-Spiele als Raster'),
                subtitle: const Text('Mehrere Spiele (Boards) nebeneinander statt als Liste.'),
                value: st.liveGrid,
                onChanged: st.setLiveGrid,
              ),
              SwitchListTile(
                key: const Key('animations'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Animationen'),
                subtitle: const Text('Zahlen zählen weich; Banner und Konfetti bei 180, Bust, Checkout und Leg-Gewinn.'),
                value: st.animations,
                onChanged: st.setAnimations,
              ),
            ]),
          ),
        );
      },
    );
  }
}
