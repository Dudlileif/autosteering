// Copyright (C) 2024 Gaute Hagen
//
// This file is part of Autosteering.
//
// Autosteering is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// Autosteering is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Autosteering.  If not, see <https://www.gnu.org/licenses/>.

import 'dart:async';

import 'package:autosteering/src/features/common/common.dart';
import 'package:autosteering/src/features/guidance/guidance.dart';
import 'package:autosteering/src/features/guidance/widgets/guidance_menu/ab_tracking_menu.dart';
import 'package:autosteering/src/features/guidance/widgets/guidance_menu/path_tracking_menu.dart';
import 'package:autosteering/src/features/guidance/widgets/guidance_menu/virtual_led_bar_menu.dart';
import 'package:autosteering/src/features/map/map.dart';
import 'package:autosteering/src/features/settings/settings.dart';
import 'package:autosteering/src/features/simulator/simulator.dart';
import 'package:autosteering/src/features/theme/theme.dart';
import 'package:autosteering/src/features/vehicle/vehicle.dart';
import 'package:autosteering/src/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:quiver/strings.dart';

/// A menu with attached submenu for working with the guidance features.
class GuidanceMenu extends ConsumerWidget {
  /// A menu with attached submenu for working with the guidance features.
  const GuidanceMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dadMode = ref.watch(enableDadModeProvider);

    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final textStyle = theme.menuButtonWithChildrenText;

    return MenuButtonWithChildren(
      text: strings.guidance,
      icon: Icons.navigation_outlined,
      menuChildren: [
        if (!dadMode)
          ListTile(
            title: Text(strings.trackingMode, style: textStyle),
            trailing: Consumer(
              builder: (context, ref, child) {
                final trackingMode = ref.watch(
                  mainVehicleProvider.select(
                    (vehicle) => vehicle.pathTrackingParameters.mode,
                  ),
                );
                return SegmentedButton<PathTrackingMode>(
                  style: theme.segmentedButtonTheme.style?.copyWith(
                    visualDensity: VisualDensity.compact,
                  ),
                  showSelectedIcon: false,
                  onSelectionChanged: (values) {
                    final oldValue = ref.read(
                      mainVehicleProvider.select(
                        (value) => value.pathTrackingParameters.mode,
                      ),
                    );

                    ref.read(simInputProvider.notifier).send(values.first);

                    // Wait a short while before saving the hopefully
                    // updated vehicle.
                    Timer(const Duration(milliseconds: 250), () {
                      final vehicle = ref.read(mainVehicleProvider);
                      ref.read(updateVehicleProvider(vehicle));
                      Logger.instance.i(
                        '''Updated vehicle path tracking mode: $oldValue -> ${vehicle.pathTrackingParameters.mode}''',
                      );
                    });
                  },
                  selected: {trackingMode},
                  segments: [
                    ButtonSegment(
                      value: PathTrackingMode.purePursuit,
                      label: Text(strings.trackingModePurePursuit),
                    ),
                    ButtonSegment(
                      value: PathTrackingMode.stanley,
                      label: Text(strings.trackingModeStanley),
                    ),
                  ],
                );
              },
            ),
          ),
        if (ref.watch(
              displayABTrackingProvider.select((value) => value != null),
            ) ||
            ref.watch(
              displayPathTrackingProvider.select((value) => value != null),
            ))
          MenuItemButton(
            leadingIcon: const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(Icons.clear),
            ),
            onPressed: () {
              ref
                ..read(simInputProvider.notifier).send((abTracking: null))
                ..read(simInputProvider.notifier).send((pathTracking: null))
                ..invalidate(configuredABTrackingProvider)
                ..invalidate(configuredPathTrackingProvider)
                ..invalidate(pathTrackingPointsProvider);
              if (ref.read(
                activeEditablePathTypeProvider.select(
                  (value) =>
                      value == EditablePathType.abCurve ||
                      value == EditablePathType.pathTracking,
                ),
              )) {
                ref
                  ..invalidate(editablePathPointsProvider)
                  ..read(activeEditablePathTypeProvider.notifier).update(null);
              }
            },
            closeOnActivate: false,
            child: Text(strings.closeActive, style: textStyle),
          ),
        if (ref.watch(
              displayABTrackingProvider.select((value) => value == null),
            ) &&
            ref.watch(
              displayPathTrackingProvider.select((value) => value == null),
            )) ...[
          if (Device.isNative) const _LoadPathTrackingMenu(),
          if (Device.isNative) const _LoadABTrackingMenu(),
          if (ref.watch(
                displayPathTrackingProvider.select((value) => value == null),
              ) &&
              ref.watch(
                displayABTrackingProvider.select((value) => value == null),
              ))
            ExportAllMenuButton(
              onPressed: () => ref.read(
                exportAllProvider(
                  directory: 'guidance',
                  dialogTitle: strings.selectExportFolder,
                ),
              ),
            ),
          if (!dadMode) const _ImportMenu(),
        ],
        if (ref.watch(
          displayABTrackingProvider.select((value) => value != null),
        )) ...[
          const _SaveABTrackingButton(),
          const _RenameABTrackingButton(),
        ],
        if (ref.watch(
          displayPathTrackingProvider.select((value) => value != null),
        )) ...[
          const _SavePathTrackingButton(),
          const _RenamePathTrackingButton(),
        ],
        if (ref.watch(
              displayABTrackingProvider.select((value) => value != null),
            ) ||
            ref.watch(
              displayPathTrackingProvider.select((value) => value != null),
            )) ...[
          const _ExportButton(),
        ],
        const ABTrackingMenu(),
        const PathTrackingMenu(),
        if (!dadMode) const VirtualLedBarMenu(),
      ],
    );
  }
}

/// A menu for loading a [PathTracking] from saved fields.
class _LoadPathTrackingMenu extends ConsumerWidget {
  /// A menu for loading a [PathTracking] from saved fields.
  const _LoadPathTrackingMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pathTrackings = ref
        .watch(savedPathTrackingsProvider)
        .maybeWhen(
          data: (data) =>
              data, // .sorted((a, b) => b.lastUsed.compareTo(a.lastUsed))
          orElse: () => <PathTracking>[],
          skipLoadingOnRefresh: false,
        );

    if (pathTrackings.isEmpty) {
      return const SizedBox.shrink();
    }
    final strings = AppLocalizations.of(context);
    final textStyle = Theme.of(context).menuButtonWithChildrenText;

    final numberFormatter = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 1,
    ).format;

    return MenuButtonWithChildren(
      text: strings.loadValue(
        strings.pathTracking.toLowerCase(),
      ),
      icon: Icons.history,
      menuChildren: pathTrackings
          .map(
            (pathTracking) => ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 200),
              child: ListTile(
                onTap: () {
                  ref.read(simInputProvider.notifier).send((
                    abTracking: null,
                  ));
                  ref.read(simInputProvider.notifier).send((
                    pathTracking: null,
                  ));
                  ref
                      .read(showPathTrackingProvider.notifier)
                      .update(value: true);
                  ref
                      .read(configuredPathTrackingProvider.notifier)
                      .update(pathTracking);
                  Logger.instance.i(
                    '''Loaded path tracking: ${pathTracking.name}.''',
                  );
                },
                trailing: Device.isNative
                    ? IconButton(
                        onPressed: () async {
                          await showDialog<bool>(
                            context: context,
                            builder: (context) => Consumer(
                              builder:
                                  (
                                    context,
                                    ref,
                                    child,
                                  ) => DeleteDialog(
                                    name:
                                        pathTracking.name ??
                                        pathTracking.link.linkValue,
                                    onDelete: () async => await ref.watch(
                                      deletePathTrackingProvider(
                                        pathTracking,
                                      ).future,
                                    ),
                                  ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.delete),
                      )
                    : null,
                title: Text(
                  pathTracking.name ?? strings.noName,
                  style: textStyle,
                ),
                subtitle: Builder(
                  builder: (context) {
                    final length =
                        pathTracking.cumulativePathSegmentLengths.last;
                    return Text('${numberFormatter(length)} m');
                  },
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

/// A menu for loading a [PathTracking] from saved fields.
class _LoadABTrackingMenu extends ConsumerWidget {
  /// A menu for loading a [PathTracking] from saved fields.
  const _LoadABTrackingMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final abTrackings = ref
        .watch(savedABTrackingsProvider)
        .maybeWhen(
          data: (data) =>
              data, // .sorted((a, b) => b.lastUsed.compareTo(a.lastUsed))
          orElse: () => <ABTracking>[],
          skipLoadingOnRefresh: false,
        );

    if (abTrackings.isEmpty) {
      return const SizedBox.shrink();
    }
    final strings = AppLocalizations.of(context);
    final textStyle = Theme.of(context).menuButtonWithChildrenText;

    return MenuButtonWithChildren(
      text: strings.loadValue(strings.abTracking),
      icon: Icons.history,
      menuChildren: abTrackings
          .map(
            (abTracking) => ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 200),
              child: ListTile(
                onTap: () {
                  ref.read(simInputProvider.notifier).send((
                    abTracking: null,
                  ));
                  ref.read(simInputProvider.notifier).send((
                    pathTracking: null,
                  ));
                  ref.read(showABTrackingProvider.notifier).update(value: true);
                  ref
                      .read(configuredABTrackingProvider.notifier)
                      .update(abTracking);
                  ref
                      .read(currentABTrackingTypeProvider.notifier)
                      .update(abTracking.type);
                  if (abTracking is APlusLine) {
                    ref
                      ..read(
                        aBPointAProvider.notifier,
                      ).update(abTracking.start)
                      ..invalidate(aBPointBProvider)
                      ..read(
                        aPlusLineBearingProvider.notifier,
                      ).update(abTracking.initialBearing);
                  } else if (abTracking is ABLine) {
                    ref
                      ..read(
                        aBPointAProvider.notifier,
                      ).update(abTracking.start)
                      ..read(
                        aBPointBProvider.notifier,
                      ).update(abTracking.end);
                  } else if (abTracking is ABCurve) {
                    ref
                      ..read(
                        aBPointAProvider.notifier,
                      ).update(abTracking.start)
                      ..read(
                        aBPointBProvider.notifier,
                      ).update(abTracking.end);
                    ref
                        .read(aBCurvePointsProvider.notifier)
                        .update(abTracking.baseLine);
                  }
                  Logger.instance.i(
                    'Loaded AB tracking: ${abTracking.name}.',
                  );
                },
                trailing: Device.isNative
                    ? IconButton(
                        onPressed: () async {
                          await showDialog<bool>(
                            context: context,
                            builder: (context) => Consumer(
                              builder:
                                  (
                                    context,
                                    ref,
                                    child,
                                  ) => DeleteDialog(
                                    name: abTracking.name ?? strings.noName,
                                    onDelete: () async => await ref.watch(
                                      deleteABTrackingProvider(
                                        abTracking,
                                      ).future,
                                    ),
                                  ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.delete),
                      )
                    : null,
                title: Text(
                  abTracking.name ?? strings.noName,
                  style: textStyle,
                ),
                subtitle: Text(abTracking.type.name),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _ImportMenu extends ConsumerWidget {
  const _ImportMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final textStyle = Theme.of(context).menuButtonWithChildrenText;

    return MenuButtonWithChildren(
      icon: Icons.file_open,
      text: strings.importAction,
      menuChildren: [
        MenuItemButton(
          onPressed: () async => await ref.watch(
            importABTrackingProvider(
              dialogTitle: strings.selectValueFile(strings.abTracking),
            ),
          ),
          closeOnActivate: false,
          child: Text(strings.abTracking, style: textStyle),
        ),
        MenuItemButton(
          onPressed: () async => await ref.watch(
            importPathTrackingProvider(
              dialogTitle: strings.selectValueFile(
                strings.pathTracking.toLowerCase(),
              ),
            ),
          ),
          closeOnActivate: false,
          child: Text(strings.pathTracking, style: textStyle),
        ),
      ],
    );
  }
}

class _ExportButton extends ConsumerWidget {
  const _ExportButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final textStyle = Theme.of(context).menuButtonWithChildrenText;

    final abTracking = ref.watch(displayABTrackingProvider);
    final pathTracking = ref.watch(displayPathTrackingProvider);

    return MenuItemButton(
      closeOnActivate: false,
      leadingIcon: const Padding(
        padding: EdgeInsets.only(left: 8),
        child: Icon(Icons.save_alt),
      ),
      onPressed: abTracking != null
          ? () async => await ref.watch(
              exportABTrackingProvider(
                abTracking,
                dialogTitle: strings.selectExportFolder,
              ).future,
            )
          : pathTracking != null
          ? () async => await ref.watch(
              exportPathTrackingProvider(
                pathTracking,
                dialogTitle: strings.selectExportFolder,
              ).future,
            )
          : null,
      child: Text(strings.exportAction, style: textStyle),
    );
  }
}

class _RenameABTrackingButton extends ConsumerWidget {
  const _RenameABTrackingButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final abTracking = ref.watch(displayABTrackingProvider);
    if (abTracking == null) {
      return const SizedBox.shrink();
    }
    final strings = AppLocalizations.of(context);
    final textStyle = Theme.of(context).menuButtonWithChildrenText;

    return MenuItemButton(
      closeOnActivate: false,
      leadingIcon: const Padding(
        padding: EdgeInsets.only(left: 8),
        child: Icon(Icons.edit),
      ),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (context) {
          var name = abTracking.name ?? '';
          return StatefulBuilder(
            builder: (context, setState) => SimpleDialog(
              title: Text(strings.nameTheValue(strings.abTracking)),
              contentPadding: const EdgeInsets.only(
                left: 24,
                top: 12,
                right: 24,
                bottom: 16,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: TextFormField(
                    decoration: InputDecoration(
                      icon: const Icon(Icons.label_outline),
                      labelText: strings.name,
                    ),
                    initialValue: name,
                    onChanged: (value) => setState(() => name = value),
                    onFieldSubmitted: (value) => setState(() => name = value),
                    keyboardType: TextInputType.text,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: (value) => isBlank(value)
                        ? strings.noNameEnteredValue(
                            strings.tracking.toLowerCase(),
                          )
                        : null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Consumer(
                    builder: (context, ref, child) => FilledButton(
                      onPressed: () {
                        if (abTracking.name != name && name.isNotEmpty) {
                          Timer(
                            const Duration(milliseconds: 100),
                            () {
                              ref
                                ..read(
                                  deleteABTrackingProvider(
                                    abTracking,
                                  ),
                                )
                                ..read(
                                  saveABTrackingProvider(
                                    abTracking
                                      ..name = name.isNotEmpty ? name : null,
                                  ),
                                );
                            },
                          );
                        }
                        Navigator.of(context).pop();
                      },
                      child: Text(
                        strings.saveValue(strings.tracking.toLowerCase()),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      child: Text(strings.renameValue(strings.abTracking), style: textStyle),
    );
  }
}

class _RenamePathTrackingButton extends ConsumerWidget {
  const _RenamePathTrackingButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pathTracking = ref.watch(displayPathTrackingProvider);
    if (pathTracking == null) {
      return const SizedBox.shrink();
    }
    final strings = AppLocalizations.of(context);
    final textStyle = Theme.of(context).menuButtonWithChildrenText;

    return MenuItemButton(
      closeOnActivate: false,
      leadingIcon: const Padding(
        padding: EdgeInsets.only(left: 8),
        child: Icon(Icons.edit),
      ),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (context) {
          var name = pathTracking.name ?? '';
          return StatefulBuilder(
            builder: (context, setState) => SimpleDialog(
              title: Text(strings.nameTheValue(strings.abTracking)),
              contentPadding: const EdgeInsets.only(
                left: 24,
                top: 12,
                right: 24,
                bottom: 16,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: TextFormField(
                    decoration: InputDecoration(
                      icon: const Icon(Icons.label_outline),
                      labelText: strings.name,
                    ),
                    initialValue: name,
                    onChanged: (value) => setState(() => name = value),
                    onFieldSubmitted: (value) => setState(() => name = value),
                    keyboardType: TextInputType.text,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: (value) => isBlank(value)
                        ? strings.noNameEnteredValue(
                            strings.tracking.toLowerCase(),
                          )
                        : null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Consumer(
                    builder: (context, ref, child) => FilledButton(
                      onPressed: () {
                        if (pathTracking.name != name && name.isNotEmpty) {
                          Timer(
                            const Duration(milliseconds: 100),
                            () {
                              ref
                                ..read(
                                  deletePathTrackingProvider(
                                    pathTracking,
                                  ),
                                )
                                ..read(
                                  savePathTrackingProvider(
                                    pathTracking
                                      ..name = name.isNotEmpty ? name : null,
                                  ),
                                );
                            },
                          );
                        }
                        Navigator.of(context).pop();
                      },
                      child: Text(
                        strings.saveValue(strings.pathTracking.toLowerCase()),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      child: Text(
        strings.renameValue(strings.pathTracking.toLowerCase()),
        style: textStyle,
      ),
    );
  }
}

class _SaveABTrackingButton extends ConsumerWidget {
  const _SaveABTrackingButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final abTracking = ref.watch(displayABTrackingProvider);
    if (abTracking == null) {
      return const SizedBox.shrink();
    }
    final strings = AppLocalizations.of(context);
    final textStyle = Theme.of(context).menuButtonWithChildrenText;

    return MenuItemButton(
      closeOnActivate: false,
      leadingIcon: const Padding(
        padding: EdgeInsets.only(left: 8),
        child: Icon(Icons.save),
      ),
      onPressed: () {
        if (abTracking.name != null) {
          ref.watch(saveABTrackingProvider(abTracking, downloadIfWeb: true));
        } else {
          unawaited(
            showDialog<void>(
              context: context,
              builder: (context) {
                var name = '';
                return StatefulBuilder(
                  builder: (context, setState) => SimpleDialog(
                    title: Text(strings.nameTheValue(strings.abTracking)),
                    contentPadding: const EdgeInsets.only(
                      left: 24,
                      top: 12,
                      right: 24,
                      bottom: 16,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: TextFormField(
                          decoration: InputDecoration(
                            icon: const Icon(Icons.label_outline),
                            labelText: strings.name,
                          ),
                          initialValue: name,
                          onChanged: (value) => setState(() => name = value),
                          onFieldSubmitted: (value) =>
                              setState(() => name = value),
                          keyboardType: TextInputType.text,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          validator: (value) => isBlank(value)
                              ? strings.noNameEnteredValue(
                                  strings.tracking.toLowerCase(),
                                )
                              : null,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Consumer(
                          builder: (context, ref, child) => FilledButton(
                            onPressed: () {
                              Timer(
                                const Duration(milliseconds: 100),
                                () {
                                  ref.read(
                                    saveABTrackingProvider(
                                      abTracking
                                        ..name = name.isNotEmpty ? name : null,
                                    ),
                                  );
                                },
                              );
                              Navigator.of(context).pop();
                            },
                            child: Text(
                              strings.saveValue(strings.tracking.toLowerCase()),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        }
      },
      child: Text(strings.saveValue(strings.abTracking), style: textStyle),
    );
  }
}

class _SavePathTrackingButton extends ConsumerWidget {
  const _SavePathTrackingButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pathTracking = ref.watch(displayPathTrackingProvider);
    if (pathTracking == null) {
      return const SizedBox.shrink();
    }
    final strings = AppLocalizations.of(context);
    final textStyle = Theme.of(context).menuButtonWithChildrenText;

    return MenuItemButton(
      closeOnActivate: false,
      leadingIcon: const Padding(
        padding: EdgeInsets.only(left: 8),
        child: Icon(Icons.save),
      ),
      onPressed: () {
        if (pathTracking.name != null) {
          ref.watch(
            savePathTrackingProvider(pathTracking, downloadIfWeb: true),
          );
        } else {
          unawaited(
            showDialog<void>(
              context: context,
              builder: (context) {
                var name = '';
                return StatefulBuilder(
                  builder: (context, setState) => SimpleDialog(
                    title: Text(
                      strings.nameTheValue(strings.pathTracking.toLowerCase()),
                    ),
                    contentPadding: const EdgeInsets.only(
                      left: 24,
                      top: 12,
                      right: 24,
                      bottom: 16,
                    ),
                    children: [
                      TextFormField(
                        decoration: InputDecoration(
                          icon: const Icon(Icons.label_outline),
                          labelText: strings.name,
                        ),
                        initialValue: name,
                        onChanged: (value) => setState(() => name = value),
                        onFieldSubmitted: (value) =>
                            setState(() => name = value),
                        keyboardType: TextInputType.text,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: (value) => isBlank(value)
                            ? strings.noNameEnteredValue(
                                strings.tracking.toLowerCase(),
                              )
                            : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Consumer(
                          builder: (context, ref, child) => FilledButton(
                            onPressed: () {
                              Timer(
                                const Duration(milliseconds: 100),
                                () {
                                  ref.read(
                                    savePathTrackingProvider(
                                      pathTracking
                                        ..name = name.isNotEmpty ? name : null,
                                    ),
                                  );
                                },
                              );
                              Navigator.of(context).pop();
                            },
                            child: Text(
                              strings.saveValue(strings.tracking.toLowerCase()),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        }
      },
      child: Text(
        strings.saveValue(strings.pathTracking.toLowerCase()),
        style: textStyle,
      ),
    );
  }
}
