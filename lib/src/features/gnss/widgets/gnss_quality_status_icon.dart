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

import 'package:autosteering/src/features/gnss/gnss.dart';
import 'package:autosteering/src/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// An icon with extendable menu for showing the status of the GNSS fix quality.
///
/// A detailed overlay can be toggled by pressing/tapping the icon.
class GnssQualityStatusIcon extends ConsumerStatefulWidget {
  /// An icon with extendable menu for showing the status of the GNSS fix
  /// quality.
  ///
  /// A detailed overlay can be toggled on and off by pressing/tapping the icon.
  ///
  /// [size] if the size of the icon.
  const GnssQualityStatusIcon({super.key, this.size});

  /// The size of the icon.
  final double? size;

  @override
  ConsumerState<GnssQualityStatusIcon> createState() =>
      _GnssQualityStatusIconState();
}

class _GnssQualityStatusIconState extends ConsumerState<GnssQualityStatusIcon> {
  final OverlayPortalController portalController = OverlayPortalController();

  String get message {
    final strings = AppLocalizations.of(context);

    final nmea = ref.watch(gnssCurrentSentenceProvider);
    final secondaryNmea = ref.watch(gnssSecondaryCurrentSentenceProvider);
    final precisionError = ref.watch(gnssPrecisionErrorProvider);

    final textLines = <String>[];

    String quality;
    if (nmea?.posMode != null) {
      quality =
          '''${nmea?.fixQuality?.name ?? GnssFixQuality.notAvailable.name} | ${nmea?.posMode}''';
    } else if (nmea?.ubxNavStatus != null) {
      quality =
          '''${nmea?.fixQuality?.name ?? GnssFixQuality.notAvailable.name} | ${nmea?.ubxNavStatus}''';
    } else {
      quality = nmea?.fixQuality?.name ?? GnssFixQuality.notAvailable.name;
    }

    String? secondaryQuality;
    if (secondaryNmea != null) {
      if (secondaryNmea.posMode != null) {
        secondaryQuality =
            '''${secondaryNmea.fixQuality?.name ?? GnssFixQuality.notAvailable.name} | ${secondaryNmea.posMode}''';
      } else if (secondaryNmea.ubxNavStatus != null) {
        secondaryQuality =
            '''${secondaryNmea.fixQuality?.name ?? GnssFixQuality.notAvailable.name} | ${secondaryNmea.ubxNavStatus}''';
      } else {
        secondaryQuality =
            secondaryNmea.fixQuality?.name ?? GnssFixQuality.notAvailable.name;
      }
    }

    switch ((quality, secondaryQuality)) {
      case (final quality, null):
        textLines.add(quality);
      case (final quality, final secondaryQuality?):
        textLines.add('M: $quality, S: $secondaryQuality');
    }

    final numberFormatterNineDecimals = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 9,
    ).format;
    final numberFormatterThreeDecimals = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 3,
    ).format;
    final numberFormatterOneDecimal = NumberFormat.decimalPatternDigits(
      locale: strings.localeName,
      decimalDigits: 1,
    ).format;

    final latitude = nmea?.latitude;
    if (latitude != null) {
      textLines.add('Lat: ${numberFormatterNineDecimals(latitude)}');
    }
    final longitude = nmea?.longitude;
    if (longitude != null) {
      textLines.add('Lon: ${numberFormatterNineDecimals(longitude)}');
    }
    final hdop = nmea?.hdop;
    if (hdop != null) {
      textLines.add('HDOP: $hdop');
    }
    final vdop = nmea?.vdop;
    if (vdop != null) {
      textLines.add('VDOP: $vdop');
    }
    final tdop = nmea?.tdop;
    if (tdop != null) {
      textLines.add('TDOP: $tdop');
    }
    var horizontalAccuracy = nmea?.horizontalAccuracy;
    if (horizontalAccuracy == null &&
        precisionError?.latitudeError != null &&
        precisionError?.longitudeError != null) {
      horizontalAccuracy =
          (precisionError!.latitudeError! + precisionError.longitudeError!) / 2;
    }
    if (horizontalAccuracy != null) {
      textLines.add(
        'Pos. Acc: ${numberFormatterThreeDecimals(horizontalAccuracy)} m',
      );
    }
    final verticalAccuracy =
        nmea?.verticalAccuracy ?? precisionError?.altitudeError;
    if (verticalAccuracy != null) {
      textLines.add(
        'Alt. Acc: ${numberFormatterThreeDecimals(verticalAccuracy)} m',
      );
    }
    final altitude = nmea?.altitudeMSL;
    if (altitude != null) {
      textLines.add('Altitude MSL: ${numberFormatterOneDecimal(altitude)} m');
    }
    final altitudeRef = nmea?.altitudeRef;
    if (altitudeRef != null &&
        nmea?.latitude != null &&
        nmea?.longitude != null) {
      textLines.add(
        'Altitude HAE: ${numberFormatterOneDecimal(altitudeRef)} m',
      );
    }

    final age = nmea?.ageOfDifferentialData;
    if (age != null) {
      textLines.add('Diff age: ${numberFormatterOneDecimal(age)} s');
    }

    if (ref.watch(gnssCurrentFrequencyProvider) case final frequency?) {
      textLines.add(
        '''${numberFormatterOneDecimal(frequency)} Hz''',
      );
    }

    final update = ref.watch(gnssLastUpdateTimeProvider);
    if (update != null) {
      final sinceLast = DateTime.now().difference(update.device).inMilliseconds;

      final delay = update.delay?.inMilliseconds;
      textLines.add(strings.sinceLastValueMs(sinceLast));
      if (delay != null) {
        textLines.add(strings.delayValueMs(delay));
      }
    }
    return textLines.join('\n');
  }

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => switch (portalController.isShowing) {
      true => portalController.hide(),
      false => portalController.show(),
    },
    child: OverlayPortal(
      controller: portalController,
      overlayChildBuilder: (context) {
        // The render box of the InkWell/icon widget. Use this to position
        // the tooltip.
        final box = this.context.findRenderObject()! as RenderBox;
        final target = box.localToGlobal(box.size.center(Offset.zero));
        return Positioned(
          top: target.dy + box.size.height / 2 + 8,
          right: 0,
          child: DecoratedBox(
            decoration:
                Theme.of(context).tooltipTheme.decoration ??
                const BoxDecoration(),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
        );
      },
      child: Consumer(
        builder: (context, ref, child) {
          final nmea = ref.watch(gnssCurrentSentenceProvider);
          final fixQuality = nmea?.fixQuality ?? GnssFixQuality.notAvailable;
          final numSatellites = nmea?.numSatellites ?? 0;
          final color = switch (fixQuality) {
            GnssFixQuality.rtk => Colors.green,
            GnssFixQuality.floatRTK || GnssFixQuality.ppsFix => Colors.lime,
            GnssFixQuality.differentialFix => Colors.yellow,
            GnssFixQuality.fix => Colors.orange,
            GnssFixQuality.notAvailable => Colors.red,
            GnssFixQuality.manualInput => Colors.purple,
            GnssFixQuality.simulation => Colors.blue,
            GnssFixQuality.estimated => Colors.blueGrey,
          };
          return Badge.count(
            count: numSatellites,
            backgroundColor: color,
            textColor:
                ThemeData.estimateBrightnessForColor(color) == Brightness.dark
                ? Colors.white
                : Colors.black,
            child: Transform.flip(
              flipX: true,
              child: Icon(
                Icons.satellite_alt,
                size: widget.size,
                color: color,
                shadows: const [
                  Shadow(offset: Offset(1, 0)),
                  Shadow(offset: Offset(0, 1)),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
