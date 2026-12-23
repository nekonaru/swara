import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_id.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('id')
  ];

  /// Title of the settings screen
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Section header for theme appearance options
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// Theme option that follows the system theme
  ///
  /// In en, this message translates to:
  /// **'Follow system'**
  String get settingsFollowSystem;

  /// Light theme option
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsLight;

  /// Dark theme option
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsDark;

  /// Section header for accent color picker
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get settingsAccentColor;

  /// Accent color name purple
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get settingsAccentPurple;

  /// Accent color name blue
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get settingsAccentBlue;

  /// Accent color name teal
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get settingsAccentTeal;

  /// Accent color name green
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get settingsAccentGreen;

  /// Accent color name orange
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get settingsAccentOrange;

  /// Accent color name red
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get settingsAccentRed;

  /// Accent color name dark purple
  ///
  /// In en, this message translates to:
  /// **'Deep purple'**
  String get settingsAccentDeepPurple;

  /// Accent color name pink
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get settingsAccentPink;

  /// Accent color name cyan
  ///
  /// In en, this message translates to:
  /// **'Cyan'**
  String get settingsAccentCyan;

  /// Accent color name light green
  ///
  /// In en, this message translates to:
  /// **'Light green'**
  String get settingsAccentLightGreen;

  /// Section header for playback options
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get settingsPlayback;

  /// Crossfade toggle title
  ///
  /// In en, this message translates to:
  /// **'Crossfade'**
  String get settingsCrossfade;

  /// Crossfade toggle subtitle
  ///
  /// In en, this message translates to:
  /// **'Seamless transition between songs (3 seconds)'**
  String get settingsCrossfadeSubtitle;

  /// Section header for equalizer presets
  ///
  /// In en, this message translates to:
  /// **'Equalizer'**
  String get settingsEqualizer;

  /// Presets and the custom curve shape the actual playback sound through the system equalizer
  ///
  /// In en, this message translates to:
  /// **'These presets shape the actual playback sound through the system equalizer. Your choice is saved between sessions.'**
  String get settingsEqualizerNote;

  /// Section header for library actions
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get settingsLibrary;

  /// Title for scanning device music files
  ///
  /// In en, this message translates to:
  /// **'Scan music files'**
  String get settingsScanFiles;

  /// Subtitle for scanning device music files
  ///
  /// In en, this message translates to:
  /// **'Check for new or removed music files on this device (offline)'**
  String get settingsScanFilesSubtitle;

  /// Title for scanning only missing metadata
  ///
  /// In en, this message translates to:
  /// **'Scan missing metadata'**
  String get settingsScanMissing;

  /// Subtitle for scanning only missing metadata
  ///
  /// In en, this message translates to:
  /// **'Fetch title/artist/cover from the internet for new songs'**
  String get settingsScanMissingSubtitle;

  /// Progress text while bulk metadata scan runs
  ///
  /// In en, this message translates to:
  /// **'Processing {progress}/{total}...'**
  String settingsScanProgress(int progress, int total);

  /// Suffix shown while the scan waits out a server rate limit
  ///
  /// In en, this message translates to:
  /// **'waiting for the server limit'**
  String get settingsScanWaiting;

  /// Estimated minutes left for the running scan
  ///
  /// In en, this message translates to:
  /// **'~{minutes} min left'**
  String settingsScanEta(int minutes);

  /// Button label that stops a running metadata scan
  ///
  /// In en, this message translates to:
  /// **'Stop scan'**
  String get settingsScanCancel;

  /// Snackbar shown after a metadata scan was cancelled
  ///
  /// In en, this message translates to:
  /// **'Scan stopped. Everything already fetched was kept.'**
  String get scanStopped;

  /// Title for rescanning all metadata
  ///
  /// In en, this message translates to:
  /// **'Rescan all metadata'**
  String get settingsRescanAll;

  /// Subtitle for rescanning all metadata
  ///
  /// In en, this message translates to:
  /// **'Fetch again from the internet for ALL songs'**
  String get settingsRescanAllSubtitle;

  /// Section header for about info
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// App version label
  ///
  /// In en, this message translates to:
  /// **'v{version}'**
  String settingsAboutVersion(String version);

  /// Developer row title
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get settingsDeveloper;

  /// Developer name
  ///
  /// In en, this message translates to:
  /// **'Nicolas Dwi Dharma'**
  String get settingsDeveloperName;

  /// About row that opens the privacy policy
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get settingsPrivacyPolicy;

  /// Confirmation dialog title for rescan all
  ///
  /// In en, this message translates to:
  /// **'Rescan all'**
  String get settingsRescanTitle;

  /// Confirmation message for rescan all
  ///
  /// In en, this message translates to:
  /// **'Fetch metadata again for all {count} songs from the internet? This takes longer.'**
  String settingsRescanMessage(int count);

  /// Confirm button to start rescan all
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get settingsRescanStart;

  /// Section header for language selection
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageSection;

  /// Label for the English language option
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Label for the Indonesian language option
  ///
  /// In en, this message translates to:
  /// **'Bahasa Indonesia'**
  String get languageIndonesian;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get error;

  /// No description provided for @empty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get empty;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failed;

  /// No description provided for @corePlayFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not play'**
  String get corePlayFailed;

  /// No description provided for @coreScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Scan failed'**
  String get coreScanFailed;

  /// No description provided for @coreUpdateFavoritesFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update favorites'**
  String get coreUpdateFavoritesFailed;

  /// No description provided for @coreSongAlreadyInPlaylist.
  ///
  /// In en, this message translates to:
  /// **'This song is already in the playlist'**
  String get coreSongAlreadyInPlaylist;

  /// No description provided for @coreRemoveFromPlaylistFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not remove the song from the playlist'**
  String get coreRemoveFromPlaylistFailed;

  /// No description provided for @coreSavePlaylistOrderFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the playlist order'**
  String get coreSavePlaylistOrderFailed;

  /// No description provided for @corePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Music access permission was denied'**
  String get corePermissionDenied;

  /// No description provided for @coreSongs.
  ///
  /// In en, this message translates to:
  /// **'songs'**
  String get coreSongs;

  /// No description provided for @playlistLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load playlist: {error}'**
  String playlistLoadFailed(String error);

  /// No description provided for @playlistReorderFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save order: {error}'**
  String playlistReorderFailed(String error);

  /// No description provided for @playlistRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove song: {error}'**
  String playlistRemoveFailed(String error);

  /// No description provided for @playlistSortCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom order'**
  String get playlistSortCustom;

  /// No description provided for @playlistSortTitleAZ.
  ///
  /// In en, this message translates to:
  /// **'Title A-Z'**
  String get playlistSortTitleAZ;

  /// No description provided for @playlistSortTitleZA.
  ///
  /// In en, this message translates to:
  /// **'Title Z-A'**
  String get playlistSortTitleZA;

  /// No description provided for @playlistSortArtistAZ.
  ///
  /// In en, this message translates to:
  /// **'Artist A-Z'**
  String get playlistSortArtistAZ;

  /// No description provided for @playlistEmpty.
  ///
  /// In en, this message translates to:
  /// **'This playlist is still empty'**
  String get playlistEmpty;

  /// No description provided for @playlistSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} songs - {duration}'**
  String playlistSummary(int count, String duration);

  /// No description provided for @playlistSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search in this playlist...'**
  String get playlistSearchHint;

  /// No description provided for @playlistPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playlistPlay;

  /// No description provided for @playlistShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get playlistShuffle;

  /// No description provided for @playlistReorderHint.
  ///
  /// In en, this message translates to:
  /// **'Press and drag to reorder'**
  String get playlistReorderHint;

  /// No description provided for @playlistNoResults.
  ///
  /// In en, this message translates to:
  /// **'No songs found'**
  String get playlistNoResults;

  /// No description provided for @historyLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load history: {error}'**
  String historyLoadFailed(String error);

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No playback history yet'**
  String get historyEmpty;

  /// No description provided for @dashboardLoadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Failed to load dashboard'**
  String get dashboardLoadFailedTitle;

  /// No description provided for @dashboardRetry.
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get dashboardRetry;

  /// No description provided for @dashboardEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty dashboard'**
  String get dashboardEmptyTitle;

  /// No description provided for @dashboardEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Listening stats will appear after you start playing songs.'**
  String get dashboardEmptySubtitle;

  /// No description provided for @dashboardTotalSongsLibrary.
  ///
  /// In en, this message translates to:
  /// **'Total songs in library'**
  String get dashboardTotalSongsLibrary;

  /// No description provided for @dashboardTotalSongs.
  ///
  /// In en, this message translates to:
  /// **'Total songs'**
  String get dashboardTotalSongs;

  /// No description provided for @dashboardTotalListened.
  ///
  /// In en, this message translates to:
  /// **'Total listened'**
  String get dashboardTotalListened;

  /// No description provided for @dashboardThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get dashboardThisMonth;

  /// No description provided for @dashboardHoursValue.
  ///
  /// In en, this message translates to:
  /// **'{hours} hours'**
  String dashboardHoursValue(String hours);

  /// No description provided for @dashboardListeningWeekTitle.
  ///
  /// In en, this message translates to:
  /// **'Listening Hours in the Last 7 Days'**
  String get dashboardListeningWeekTitle;

  /// No description provided for @dashboardWeekTotal.
  ///
  /// In en, this message translates to:
  /// **'{hours} hours total'**
  String dashboardWeekTotal(String hours);

  /// No description provided for @dashboardTopSongs.
  ///
  /// In en, this message translates to:
  /// **'Top 5 Songs'**
  String get dashboardTopSongs;

  /// No description provided for @dashboardUnknownSong.
  ///
  /// In en, this message translates to:
  /// **'Song #{id}'**
  String dashboardUnknownSong(int id);

  /// No description provided for @dashboardPlayCount.
  ///
  /// In en, this message translates to:
  /// **'{count}x played'**
  String dashboardPlayCount(int count);

  /// No description provided for @dashboardPlayFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to play song: {error}'**
  String dashboardPlayFailed(String error);

  /// No description provided for @dashboardTopArtists.
  ///
  /// In en, this message translates to:
  /// **'Top 5 Artists'**
  String get dashboardTopArtists;

  /// No description provided for @dashboardGenreTitle.
  ///
  /// In en, this message translates to:
  /// **'Genre Distribution'**
  String get dashboardGenreTitle;

  /// No description provided for @dashboardGenreCount.
  ///
  /// In en, this message translates to:
  /// **'{count} genres'**
  String dashboardGenreCount(int count);

  /// No description provided for @dashboardNeverPlayedTitle.
  ///
  /// In en, this message translates to:
  /// **'Never Played'**
  String get dashboardNeverPlayedTitle;

  /// No description provided for @dashboardSongCount.
  ///
  /// In en, this message translates to:
  /// **'{count} songs'**
  String dashboardSongCount(int count);

  /// No description provided for @dashboardNeverPlayedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} songs in your library have never been played.'**
  String dashboardNeverPlayedSubtitle(int count);

  /// No description provided for @dashboardPlayAll.
  ///
  /// In en, this message translates to:
  /// **'Play All'**
  String get dashboardPlayAll;

  /// No description provided for @dashboardWeekActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'This Week Activity'**
  String get dashboardWeekActivityTitle;

  /// No description provided for @dashboardNoWeekActivity.
  ///
  /// In en, this message translates to:
  /// **'No activity this week yet.'**
  String get dashboardNoWeekActivity;

  /// No description provided for @dashboardActiveDays.
  ///
  /// In en, this message translates to:
  /// **'{count} of 7 days actively listening'**
  String dashboardActiveDays(int count);

  /// No description provided for @dashboardNeverPlayedSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'{count} songs never played'**
  String dashboardNeverPlayedSheetTitle(int count);

  /// No description provided for @dashboardDaySun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get dashboardDaySun;

  /// No description provided for @dashboardDayMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get dashboardDayMon;

  /// No description provided for @dashboardDayTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get dashboardDayTue;

  /// No description provided for @dashboardDayWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get dashboardDayWed;

  /// No description provided for @dashboardDayThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get dashboardDayThu;

  /// No description provided for @dashboardDayFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get dashboardDayFri;

  /// No description provided for @dashboardDaySat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get dashboardDaySat;

  /// No description provided for @dashboardTooltipMinutes.
  ///
  /// In en, this message translates to:
  /// **'{mins}m'**
  String dashboardTooltipMinutes(int mins);

  /// No description provided for @dashboardTooltipHours.
  ///
  /// In en, this message translates to:
  /// **'{hours}h'**
  String dashboardTooltipHours(String hours);

  /// No description provided for @editMetadataValidationEmpty.
  ///
  /// In en, this message translates to:
  /// **'Title, artist, and album cannot be empty'**
  String get editMetadataValidationEmpty;

  /// No description provided for @editMetadataSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save: {error}'**
  String editMetadataSaveFailed(String error);

  /// No description provided for @editMetadataRescanTitle.
  ///
  /// In en, this message translates to:
  /// **'Rescan from the Internet?'**
  String get editMetadataRescanTitle;

  /// No description provided for @editMetadataRescanMessage.
  ///
  /// In en, this message translates to:
  /// **'Data from the internet will overwrite your manual edits in this form. Continue?'**
  String get editMetadataRescanMessage;

  /// No description provided for @editMetadataRescanConfirm.
  ///
  /// In en, this message translates to:
  /// **'Yes, Overwrite'**
  String get editMetadataRescanConfirm;

  /// No description provided for @editMetadataRescanFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to rescan: {error}'**
  String editMetadataRescanFailed(String error);

  /// No description provided for @editMetadataRescanSuccess.
  ///
  /// In en, this message translates to:
  /// **'Metadata updated from the internet'**
  String get editMetadataRescanSuccess;

  /// No description provided for @editMetadataTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Metadata'**
  String get editMetadataTitle;

  /// No description provided for @editMetadataFetching.
  ///
  /// In en, this message translates to:
  /// **'Fetching data...'**
  String get editMetadataFetching;

  /// No description provided for @editMetadataRescanButton.
  ///
  /// In en, this message translates to:
  /// **'Rescan from the Internet'**
  String get editMetadataRescanButton;

  /// No description provided for @editMetadataFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get editMetadataFieldTitle;

  /// No description provided for @editMetadataFieldArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get editMetadataFieldArtist;

  /// No description provided for @editMetadataFieldAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get editMetadataFieldAlbum;

  /// No description provided for @editMetadataFieldGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get editMetadataFieldGenre;

  /// No description provided for @editMetadataFieldRegion.
  ///
  /// In en, this message translates to:
  /// **'Region Origin'**
  String get editMetadataFieldRegion;

  /// No description provided for @editMetadataEditLyricsButton.
  ///
  /// In en, this message translates to:
  /// **'Edit Lyrics (separate page)'**
  String get editMetadataEditLyricsButton;

  /// No description provided for @editMetadataSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get editMetadataSaveButton;

  /// No description provided for @editLyricsClipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Clipboard is empty, no text to paste'**
  String get editLyricsClipboardEmpty;

  /// No description provided for @editLyricsPasteTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste Lyrics'**
  String get editLyricsPasteTitle;

  /// No description provided for @editLyricsPasteMessage.
  ///
  /// In en, this message translates to:
  /// **'There are already lyrics here. Overwrite them (start over) or append to the existing lyrics?'**
  String get editLyricsPasteMessage;

  /// No description provided for @editLyricsAppend.
  ///
  /// In en, this message translates to:
  /// **'Append'**
  String get editLyricsAppend;

  /// No description provided for @editLyricsOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get editLyricsOverwrite;

  /// No description provided for @editLyricsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save lyrics: {error}'**
  String editLyricsSaveFailed(String error);

  /// No description provided for @editLyricsTruncated.
  ///
  /// In en, this message translates to:
  /// **'Lyrics exceeded 100KB and were trimmed when saved'**
  String get editLyricsTruncated;

  /// No description provided for @editLyricsTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Lyrics: {title}'**
  String editLyricsTitle(String title);

  /// No description provided for @editLyricsPasteButton.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get editLyricsPasteButton;

  /// No description provided for @editLyricsSearchWeb.
  ///
  /// In en, this message translates to:
  /// **'Search on Web'**
  String get editLyricsSearchWeb;

  /// No description provided for @editLyricsHint.
  ///
  /// In en, this message translates to:
  /// **'No lyrics yet. Paste from clipboard, search the web, or type manually here.'**
  String get editLyricsHint;

  /// No description provided for @editLyricsSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save Lyrics'**
  String get editLyricsSaveButton;

  /// No description provided for @songOptionsPlayNext.
  ///
  /// In en, this message translates to:
  /// **'Play Next'**
  String get songOptionsPlayNext;

  /// No description provided for @songOptionsAddedPlayNext.
  ///
  /// In en, this message translates to:
  /// **'Added to play next'**
  String get songOptionsAddedPlayNext;

  /// No description provided for @songOptionsAddToQueueEnd.
  ///
  /// In en, this message translates to:
  /// **'Add to End of Queue'**
  String get songOptionsAddToQueueEnd;

  /// No description provided for @songOptionsAddedToQueue.
  ///
  /// In en, this message translates to:
  /// **'Added to queue'**
  String get songOptionsAddedToQueue;

  /// No description provided for @songOptionsAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to Favorites'**
  String get songOptionsAddFavorite;

  /// No description provided for @songOptionsRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from Favorites'**
  String get songOptionsRemoveFavorite;

  /// No description provided for @songOptionsFavoriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update favorite: {error}'**
  String songOptionsFavoriteFailed(String error);

  /// No description provided for @songOptionsAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get songOptionsAddToPlaylist;

  /// No description provided for @songOptionsRename.
  ///
  /// In en, this message translates to:
  /// **'Rename Song'**
  String get songOptionsRename;

  /// No description provided for @songOptionsEditMetadata.
  ///
  /// In en, this message translates to:
  /// **'Edit Metadata'**
  String get songOptionsEditMetadata;

  /// No description provided for @songOptionsScanMetadata.
  ///
  /// In en, this message translates to:
  /// **'Scan metadata'**
  String get songOptionsScanMetadata;

  /// No description provided for @songOptionsRemoveFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Remove from This Playlist'**
  String get songOptionsRemoveFromPlaylist;

  /// No description provided for @songOptionsRemoveFromPlaylistFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove from playlist: {error}'**
  String songOptionsRemoveFromPlaylistFailed(String error);

  /// No description provided for @songOptionsRemovedFromPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Removed from this playlist only'**
  String get songOptionsRemovedFromPlaylist;

  /// No description provided for @songOptionsDeleteFromLibrary.
  ///
  /// In en, this message translates to:
  /// **'Delete from Library'**
  String get songOptionsDeleteFromLibrary;

  /// No description provided for @songOptionsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Song'**
  String get songOptionsDeleteTitle;

  /// No description provided for @songOptionsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{title}\" from All Songs, Folders, Favorites, and Playlists? The original file on your phone is kept - it will appear again if the folder is rescanned.'**
  String songOptionsDeleteConfirm(String title);

  /// No description provided for @songOptionsDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete song: {error}'**
  String songOptionsDeleteFailed(String error);

  /// No description provided for @songOptionsRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to rename: {error}'**
  String songOptionsRenameFailed(String error);

  /// No description provided for @songOptionsCreatePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Create New Playlist'**
  String get songOptionsCreatePlaylist;

  /// No description provided for @songOptionsPlaylistNameTitle.
  ///
  /// In en, this message translates to:
  /// **'Playlist Name'**
  String get songOptionsPlaylistNameTitle;

  /// No description provided for @songOptionsAddToPlaylistFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to add to playlist: {error}'**
  String songOptionsAddToPlaylistFailed(String error);

  /// No description provided for @songOptionsPlaylistCreated.
  ///
  /// In en, this message translates to:
  /// **'Playlist \"{name}\" created and song added'**
  String songOptionsPlaylistCreated(String name);

  /// No description provided for @songOptionsPlaylistExists.
  ///
  /// In en, this message translates to:
  /// **'Playlist \"{name}\" already exists, pick it from the list'**
  String songOptionsPlaylistExists(String name);

  /// No description provided for @songOptionsCreatePlaylistFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to create playlist: {error}'**
  String songOptionsCreatePlaylistFailed(String error);

  /// No description provided for @librarySortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get librarySortBy;

  /// No description provided for @librarySortTitleAsc.
  ///
  /// In en, this message translates to:
  /// **'Title ↑'**
  String get librarySortTitleAsc;

  /// No description provided for @librarySortTitleDesc.
  ///
  /// In en, this message translates to:
  /// **'Title ↓'**
  String get librarySortTitleDesc;

  /// No description provided for @librarySortArtistAsc.
  ///
  /// In en, this message translates to:
  /// **'Artist ↑'**
  String get librarySortArtistAsc;

  /// No description provided for @librarySortArtistDesc.
  ///
  /// In en, this message translates to:
  /// **'Artist ↓'**
  String get librarySortArtistDesc;

  /// No description provided for @librarySortAlbumAsc.
  ///
  /// In en, this message translates to:
  /// **'Album ↑'**
  String get librarySortAlbumAsc;

  /// No description provided for @librarySortAlbumDesc.
  ///
  /// In en, this message translates to:
  /// **'Album ↓'**
  String get librarySortAlbumDesc;

  /// No description provided for @librarySortDateNewest.
  ///
  /// In en, this message translates to:
  /// **'Date ↑'**
  String get librarySortDateNewest;

  /// No description provided for @librarySortDateOldest.
  ///
  /// In en, this message translates to:
  /// **'Date ↓'**
  String get librarySortDateOldest;

  /// No description provided for @librarySortGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre ↑'**
  String get librarySortGenre;

  /// No description provided for @libraryCreatePlaylistFirst.
  ///
  /// In en, this message translates to:
  /// **'Create a playlist first in the Collections tab'**
  String get libraryCreatePlaylistFirst;

  /// No description provided for @libraryChoosePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Choose playlist'**
  String get libraryChoosePlaylist;

  /// No description provided for @libraryAddedToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'{count} songs added to {name}'**
  String libraryAddedToPlaylist(int count, String name);

  /// No description provided for @librarySelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String librarySelectedCount(int count);

  /// No description provided for @libraryAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get libraryAddToPlaylist;

  /// No description provided for @libraryAddToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get libraryAddToFavorites;

  /// No description provided for @librarySongCount.
  ///
  /// In en, this message translates to:
  /// **'{count} songs'**
  String librarySongCount(int count);

  /// No description provided for @librarySongCountDuration.
  ///
  /// In en, this message translates to:
  /// **'{count} songs · {duration}'**
  String librarySongCountDuration(int count, String duration);

  /// No description provided for @libraryScanMetadata.
  ///
  /// In en, this message translates to:
  /// **'Scan metadata'**
  String get libraryScanMetadata;

  /// No description provided for @libraryStartPlaying.
  ///
  /// In en, this message translates to:
  /// **'Start playing'**
  String get libraryStartPlaying;

  /// No description provided for @libraryShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get libraryShuffle;

  /// No description provided for @libraryScanningMusic.
  ///
  /// In en, this message translates to:
  /// **'Scanning music...'**
  String get libraryScanningMusic;

  /// No description provided for @libraryNoMusic.
  ///
  /// In en, this message translates to:
  /// **'No music yet'**
  String get libraryNoMusic;

  /// No description provided for @libraryScanMusic.
  ///
  /// In en, this message translates to:
  /// **'Scan Music'**
  String get libraryScanMusic;

  /// No description provided for @libraryOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get libraryOpenSettings;

  /// No description provided for @libraryScanMissing.
  ///
  /// In en, this message translates to:
  /// **'Scan missing metadata'**
  String get libraryScanMissing;

  /// No description provided for @libraryRescanAll.
  ///
  /// In en, this message translates to:
  /// **'Rescan all'**
  String get libraryRescanAll;

  /// No description provided for @libraryRescanConfirm.
  ///
  /// In en, this message translates to:
  /// **'Fetch metadata again for {count} songs?'**
  String libraryRescanConfirm(int count);

  /// No description provided for @libraryStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get libraryStart;

  /// No description provided for @libraryPlayFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to play song: {error}'**
  String libraryPlayFailed(String error);

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search music...'**
  String get searchHint;

  /// No description provided for @searchFilterSong.
  ///
  /// In en, this message translates to:
  /// **'Song'**
  String get searchFilterSong;

  /// No description provided for @searchFilterAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get searchFilterAlbum;

  /// No description provided for @searchFilterArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get searchFilterArtist;

  /// No description provided for @searchFilterFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get searchFilterFolder;

  /// No description provided for @searchFilterGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get searchFilterGenre;

  /// No description provided for @searchPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Search your music'**
  String get searchPromptTitle;

  /// No description provided for @searchPromptSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Type a title, artist, album, or more'**
  String get searchPromptSubtitle;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get searchNoResults;

  /// No description provided for @searchNotFound.
  ///
  /// In en, this message translates to:
  /// **'\"{query}\" not found'**
  String searchNotFound(String query);

  /// No description provided for @searchResultCount.
  ///
  /// In en, this message translates to:
  /// **'{count} results'**
  String searchResultCount(int count);

  /// No description provided for @searchOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get searchOther;

  /// No description provided for @albumsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No album data yet.'**
  String get albumsEmpty;

  /// No description provided for @albumsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} albums'**
  String albumsCount(int count);

  /// No description provided for @collectionsNewPlaylist.
  ///
  /// In en, this message translates to:
  /// **'New Playlist'**
  String get collectionsNewPlaylist;

  /// No description provided for @collectionsPlaylistNameHint.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get collectionsPlaylistNameHint;

  /// No description provided for @collectionsDeletePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Delete Playlist'**
  String get collectionsDeletePlaylist;

  /// No description provided for @collectionsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String collectionsDeleteConfirm(String name);

  /// No description provided for @collectionsDeletePlaylistConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist \"{name}\"?'**
  String collectionsDeletePlaylistConfirm(String name);

  /// No description provided for @collectionsFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get collectionsFavorites;

  /// No description provided for @collectionsRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get collectionsRecentlyAdded;

  /// No description provided for @collectionsRecentlyPlayed.
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get collectionsRecentlyPlayed;

  /// No description provided for @collectionsMostPlayed.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get collectionsMostPlayed;

  /// No description provided for @collectionsRecentlyAddedTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get collectionsRecentlyAddedTitle;

  /// No description provided for @collectionsRecentlyPlayedTitle.
  ///
  /// In en, this message translates to:
  /// **'Recently Played'**
  String get collectionsRecentlyPlayedTitle;

  /// No description provided for @collectionsMostPlayedTitle.
  ///
  /// In en, this message translates to:
  /// **'Most Played'**
  String get collectionsMostPlayedTitle;

  /// No description provided for @collectionsSortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name ↑'**
  String get collectionsSortNameAsc;

  /// No description provided for @collectionsSortNameDesc.
  ///
  /// In en, this message translates to:
  /// **'Name ↓'**
  String get collectionsSortNameDesc;

  /// No description provided for @collectionsPlaylistCount.
  ///
  /// In en, this message translates to:
  /// **'{count} playlists'**
  String collectionsPlaylistCount(int count);

  /// No description provided for @collectionsPlaylistCountAlt.
  ///
  /// In en, this message translates to:
  /// **'{count} playlists'**
  String collectionsPlaylistCountAlt(int count);

  /// No description provided for @collectionsNoPlaylists.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet'**
  String get collectionsNoPlaylists;

  /// No description provided for @collectionsCreatePlaylist.
  ///
  /// In en, this message translates to:
  /// **'Create Playlist'**
  String get collectionsCreatePlaylist;

  /// No description provided for @collectionsFavoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get collectionsFavoritesEmpty;

  /// No description provided for @collectionsFavoritesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the heart icon on a song to add it'**
  String get collectionsFavoritesHint;

  /// No description provided for @collectionsRecentlyAddedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No songs added yet.'**
  String get collectionsRecentlyAddedEmpty;

  /// No description provided for @collectionsMostPlayedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No playback data yet'**
  String get collectionsMostPlayedEmpty;

  /// No description provided for @collectionsMostPlayedHint.
  ///
  /// In en, this message translates to:
  /// **'Play songs to see statistics'**
  String get collectionsMostPlayedHint;

  /// No description provided for @foldersLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load folders: {error}'**
  String foldersLoadFailed(String error);

  /// No description provided for @foldersShownAgain.
  ///
  /// In en, this message translates to:
  /// **'Folder shown again'**
  String get foldersShownAgain;

  /// No description provided for @foldersHidden.
  ///
  /// In en, this message translates to:
  /// **'Folder hidden from library'**
  String get foldersHidden;

  /// No description provided for @foldersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No music folders detected yet.'**
  String get foldersEmpty;

  /// No description provided for @foldersCount.
  ///
  /// In en, this message translates to:
  /// **'{count} folders'**
  String foldersCount(int count);

  /// No description provided for @foldersSortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name ↑'**
  String get foldersSortNameAsc;

  /// No description provided for @foldersSortNameDesc.
  ///
  /// In en, this message translates to:
  /// **'Name ↓'**
  String get foldersSortNameDesc;

  /// No description provided for @foldersSortCount.
  ///
  /// In en, this message translates to:
  /// **'Song count'**
  String get foldersSortCount;

  /// No description provided for @foldersSortCountShort.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get foldersSortCountShort;

  /// No description provided for @foldersHideHidden.
  ///
  /// In en, this message translates to:
  /// **'Hide hidden folders'**
  String get foldersHideHidden;

  /// No description provided for @foldersShowHidden.
  ///
  /// In en, this message translates to:
  /// **'Show hidden folders'**
  String get foldersShowHidden;

  /// No description provided for @foldersNoSongs.
  ///
  /// In en, this message translates to:
  /// **'No songs'**
  String get foldersNoSongs;

  /// No description provided for @foldersAllScanned.
  ///
  /// In en, this message translates to:
  /// **'All songs in this folder have already been scanned'**
  String get foldersAllScanned;

  /// No description provided for @foldersScanDone.
  ///
  /// In en, this message translates to:
  /// **'Finished scanning this folder\'s metadata'**
  String get foldersScanDone;

  /// No description provided for @foldersSortTitleAsc.
  ///
  /// In en, this message translates to:
  /// **'Title ↑'**
  String get foldersSortTitleAsc;

  /// No description provided for @foldersSortTitleDesc.
  ///
  /// In en, this message translates to:
  /// **'Title ↓'**
  String get foldersSortTitleDesc;

  /// No description provided for @foldersSortArtistAsc.
  ///
  /// In en, this message translates to:
  /// **'Artist ↑'**
  String get foldersSortArtistAsc;

  /// No description provided for @foldersSortDate.
  ///
  /// In en, this message translates to:
  /// **'Date ↑'**
  String get foldersSortDate;

  /// No description provided for @artistsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No artist data yet.'**
  String get artistsEmpty;

  /// No description provided for @artistsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} artists'**
  String artistsCount(int count);

  /// No description provided for @genresEmpty.
  ///
  /// In en, this message translates to:
  /// **'No genre data yet.'**
  String get genresEmpty;

  /// No description provided for @genresCount.
  ///
  /// In en, this message translates to:
  /// **'{count} genres'**
  String genresCount(int count);

  /// No description provided for @homeLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get homeLibrary;

  /// No description provided for @homeCollection.
  ///
  /// In en, this message translates to:
  /// **'Collection'**
  String get homeCollection;

  /// No description provided for @homeDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get homeDashboard;

  /// No description provided for @homeTabSongs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get homeTabSongs;

  /// No description provided for @homeTabAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get homeTabAlbums;

  /// No description provided for @homeTabArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get homeTabArtists;

  /// No description provided for @homeTabFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get homeTabFolders;

  /// No description provided for @homeTabGenres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get homeTabGenres;

  /// No description provided for @homeTabSettings.
  ///
  /// In en, this message translates to:
  /// **'Tab settings'**
  String get homeTabSettings;

  /// No description provided for @homeTabReorderHint.
  ///
  /// In en, this message translates to:
  /// **'Drag tabs to reorder'**
  String get homeTabReorderHint;

  /// No description provided for @homeReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get homeReset;

  /// No description provided for @homeApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get homeApply;

  /// No description provided for @homeMinOneTab.
  ///
  /// In en, this message translates to:
  /// **'At least 1 tab must be active'**
  String get homeMinOneTab;

  /// No description provided for @homeSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeSettings;

  /// No description provided for @homeLoadLibraryFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load library: {error}'**
  String homeLoadLibraryFailed(String error);

  /// No description provided for @homePressAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Press again to exit'**
  String get homePressAgainToExit;

  /// No description provided for @playerPlaybackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get playerPlaybackSpeed;

  /// No description provided for @playerCannotOpenBrowser.
  ///
  /// In en, this message translates to:
  /// **'Cannot open the browser'**
  String get playerCannotOpenBrowser;

  /// No description provided for @playerSearchOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to open search'**
  String get playerSearchOpenFailed;

  /// No description provided for @playerLyricsFound.
  ///
  /// In en, this message translates to:
  /// **'Lyrics found!'**
  String get playerLyricsFound;

  /// No description provided for @playerLyricsNotFoundHint.
  ///
  /// In en, this message translates to:
  /// **'Lyrics still not found, try adding them manually'**
  String get playerLyricsNotFoundHint;

  /// No description provided for @playerSongsRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count} more songs'**
  String playerSongsRemaining(int count);

  /// No description provided for @playerEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No song is playing yet'**
  String get playerEmptyState;

  /// No description provided for @playerTapToReturnToCover.
  ///
  /// In en, this message translates to:
  /// **'Tap to return to the cover'**
  String get playerTapToReturnToCover;

  /// No description provided for @playerEditLyrics.
  ///
  /// In en, this message translates to:
  /// **'Edit Lyrics'**
  String get playerEditLyrics;

  /// No description provided for @playerLyricsNotFound.
  ///
  /// In en, this message translates to:
  /// **'Lyrics not found'**
  String get playerLyricsNotFound;

  /// No description provided for @playerTapHereToReturnToCover.
  ///
  /// In en, this message translates to:
  /// **'Tap here to return to the cover'**
  String get playerTapHereToReturnToCover;

  /// No description provided for @playerSearchOnGoogle.
  ///
  /// In en, this message translates to:
  /// **'Search on Google'**
  String get playerSearchOnGoogle;

  /// No description provided for @playerAutoSearch.
  ///
  /// In en, this message translates to:
  /// **'Auto Search'**
  String get playerAutoSearch;

  /// No description provided for @playerAddManually.
  ///
  /// In en, this message translates to:
  /// **'Add Manually'**
  String get playerAddManually;

  /// No description provided for @playerPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get playerPrevious;

  /// No description provided for @playerNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get playerNext;

  /// No description provided for @playerFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get playerFavorite;

  /// No description provided for @playerAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get playerAddToPlaylist;

  /// No description provided for @playerSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get playerSleepTimer;

  /// No description provided for @queueTitle.
  ///
  /// In en, this message translates to:
  /// **'Play Queue'**
  String get queueTitle;

  /// No description provided for @queueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get queueEmpty;

  /// No description provided for @queueReorderHint.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to reorder - swipe left to remove'**
  String get queueReorderHint;

  /// No description provided for @sleepTitle.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get sleepTitle;

  /// No description provided for @sleepQuickPresets.
  ///
  /// In en, this message translates to:
  /// **'Quick presets'**
  String get sleepQuickPresets;

  /// No description provided for @sleepCustomDuration.
  ///
  /// In en, this message translates to:
  /// **'Custom duration'**
  String get sleepCustomDuration;

  /// No description provided for @sleepSetTimeAboveZero.
  ///
  /// In en, this message translates to:
  /// **'Set a time greater than 0'**
  String get sleepSetTimeAboveZero;

  /// No description provided for @sleepRemaining.
  ///
  /// In en, this message translates to:
  /// **'remaining'**
  String get sleepRemaining;

  /// No description provided for @sleepFinishLastSong.
  ///
  /// In en, this message translates to:
  /// **'Finish the last song'**
  String get sleepFinishLastSong;

  /// No description provided for @sleepSongsRemaining.
  ///
  /// In en, this message translates to:
  /// **'songs remaining'**
  String get sleepSongsRemaining;

  /// No description provided for @sleepStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get sleepStop;

  /// No description provided for @sleepTimeMode.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get sleepTimeMode;

  /// No description provided for @sleepSongMode.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get sleepSongMode;

  /// No description provided for @sleepStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get sleepStart;

  /// No description provided for @sleepSongUnit.
  ///
  /// In en, this message translates to:
  /// **'songs'**
  String get sleepSongUnit;

  /// No description provided for @sleepUnitIncrease.
  ///
  /// In en, this message translates to:
  /// **'Increase {unit}'**
  String sleepUnitIncrease(String unit);

  /// No description provided for @sleepUnitDecrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease {unit}'**
  String sleepUnitDecrease(String unit);

  /// No description provided for @sleepTimerStopped.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer stopped'**
  String get sleepTimerStopped;

  /// Button to render the next page of a long song list
  ///
  /// In en, this message translates to:
  /// **'Load more ({shown} of {total})'**
  String loadMore(int shown, int total);

  /// Button that seeks 10 seconds backwards
  ///
  /// In en, this message translates to:
  /// **'10 seconds back'**
  String get playerSeekBack;

  /// Button that seeks 10 seconds forward
  ///
  /// In en, this message translates to:
  /// **'10 seconds forward'**
  String get playerSeekForward;

  /// Song details sheet title
  ///
  /// In en, this message translates to:
  /// **'Song details'**
  String get songDetailsTitle;

  /// Song genre field label
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get songDetailsGenre;

  /// Song duration field label
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get songDetailsDuration;

  /// Song file size field label
  ///
  /// In en, this message translates to:
  /// **'File size'**
  String get songDetailsSize;

  /// Song format field label
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get songDetailsFormat;

  /// Number of times the song has been played
  ///
  /// In en, this message translates to:
  /// **'Plays'**
  String get songDetailsPlayCount;

  /// Song file path field label
  ///
  /// In en, this message translates to:
  /// **'File path'**
  String get songDetailsPath;

  /// How many times the song has been played
  ///
  /// In en, this message translates to:
  /// **'Played {count} times'**
  String songDetailsPlays(int count);

  /// Artist field label on the song details sheet
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get songDetailsArtist;

  /// Album field label on the song details sheet
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get songDetailsAlbum;

  /// Sleep timer state while volume fades out
  ///
  /// In en, this message translates to:
  /// **'Fading out...'**
  String get sleepFadingOut;

  /// Subtitle while sleep fade out runs
  ///
  /// In en, this message translates to:
  /// **'Stopping playback'**
  String get sleepStoppingPlayback;

  /// Error when auto playlist sync fails
  ///
  /// In en, this message translates to:
  /// **'Failed to update auto playlists: {error}'**
  String autoPlaylistError(String error);

  /// Badge marking an auto-generated playlist
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get autoBadge;

  /// Tooltip for reshuffling the Daily Mix playlist
  ///
  /// In en, this message translates to:
  /// **'Reshuffle Daily Mix'**
  String get reshuffleDailyMix;

  /// Menu label to reshuffle the Daily Mix
  ///
  /// In en, this message translates to:
  /// **'Reshuffle'**
  String get reshuffle;

  /// Skip onboarding button
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardSkip;

  /// Onboarding next button
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardNext;

  /// Onboarding finish button
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get onboardGetStarted;

  /// Onboarding page 1 title
  ///
  /// In en, this message translates to:
  /// **'Welcome to Swara'**
  String get onboardTitle1;

  /// Onboarding page 1 description
  ///
  /// In en, this message translates to:
  /// **'Your offline music player. Grant audio access so Swara can list the songs already on your device.'**
  String get onboardDesc1;

  /// Onboarding page 2 title
  ///
  /// In en, this message translates to:
  /// **'Automatic metadata and lyrics'**
  String get onboardTitle2;

  /// Onboarding page 2 description
  ///
  /// In en, this message translates to:
  /// **'Swara fills in missing album art, artist info, and lyrics automatically so your library always looks complete.'**
  String get onboardDesc2;

  /// Onboarding page 3 title
  ///
  /// In en, this message translates to:
  /// **'Ready to listen'**
  String get onboardTitle3;

  /// Onboarding page 3 description
  ///
  /// In en, this message translates to:
  /// **'Browse songs, build playlists, and check your listening stats on the dashboard. Tap Get Started to begin.'**
  String get onboardDesc3;

  /// Settings section for backup and cache
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get dataSection;

  /// Export backup row title
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get dataExport;

  /// Export backup row subtitle
  ///
  /// In en, this message translates to:
  /// **'Copy playlists, favorites, and history as JSON'**
  String get dataExportSubtitle;

  /// Import backup row title
  ///
  /// In en, this message translates to:
  /// **'Import backup'**
  String get dataImport;

  /// Import backup row subtitle
  ///
  /// In en, this message translates to:
  /// **'Restore from pasted backup JSON'**
  String get dataImportSubtitle;

  /// Art cache row title
  ///
  /// In en, this message translates to:
  /// **'Album art cache'**
  String get dataArtCache;

  /// Art cache subtitle while measuring
  ///
  /// In en, this message translates to:
  /// **'Measuring cache...'**
  String get dataArtCacheMeasuring;

  /// Art cache size subtitle
  ///
  /// In en, this message translates to:
  /// **'{bytes} in {files} files'**
  String dataArtCacheUsage(String bytes, int files);

  /// Refresh art cache measurement
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get dataRefresh;

  /// Clear art cache row title
  ///
  /// In en, this message translates to:
  /// **'Clear art cache'**
  String get dataClearArtCache;

  /// Clear art cache row subtitle
  ///
  /// In en, this message translates to:
  /// **'Delete cover files and clear references'**
  String get dataClearArtCacheSubtitle;

  /// Export dialog title
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get dataExportTitle;

  /// Export dialog message
  ///
  /// In en, this message translates to:
  /// **'Backup ready: {chars} characters, {size}. Copy it to the clipboard for safekeeping.'**
  String dataExportReady(int chars, String size);

  /// Copy backup to clipboard
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get dataCopy;

  /// Backup copied confirmation
  ///
  /// In en, this message translates to:
  /// **'Backup copied to clipboard'**
  String get dataCopied;

  /// Export failure message
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String dataExportFailed(String error);

  /// Import dialog title
  ///
  /// In en, this message translates to:
  /// **'Import backup'**
  String get dataImportTitle;

  /// Import dialog prompt
  ///
  /// In en, this message translates to:
  /// **'Paste a backup JSON string, or load it from the clipboard.'**
  String get dataImportPrompt;

  /// Import text field hint
  ///
  /// In en, this message translates to:
  /// **'Paste backup JSON here'**
  String get dataImportHint;

  /// Paste from clipboard
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get dataPaste;

  /// Import confirm button
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get dataImportAction;

  /// Import confirmation title
  ///
  /// In en, this message translates to:
  /// **'Confirm import'**
  String get dataConfirmImportTitle;

  /// Import confirmation message
  ///
  /// In en, this message translates to:
  /// **'Import will add missing playlists, favorites, and history entries. Continue?'**
  String get dataConfirmImportMessage;

  /// Import success summary
  ///
  /// In en, this message translates to:
  /// **'Import done: {playlists} playlists, {members} members, {favorites} favorites, {entries} history entries'**
  String dataImportDone(int playlists, int members, int favorites, int entries);

  /// Import failure message
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String dataImportFailed(String error);

  /// Import found nothing in the backup matching the current library
  ///
  /// In en, this message translates to:
  /// **'The backup contains no entries that match this library (songs were deleted or the backup comes from another device).'**
  String get dataImportFailedNoMatch;

  /// Import failed on a damaged or unreadable backup file
  ///
  /// In en, this message translates to:
  /// **'Import failed. The backup file could not be read or was corrupted.'**
  String get dataImportFailedCheckJson;

  /// Backup rows skipped because their source songs are missing
  ///
  /// In en, this message translates to:
  /// **'{members} playlist members and {favorites} favorites skipped; {entries} history rows skipped (songs no longer in this library).'**
  String dataImportSkipped(int members, int favorites, int entries);

  /// Clear cache confirmation title
  ///
  /// In en, this message translates to:
  /// **'Clear art cache?'**
  String get dataClearConfirmTitle;

  /// Generic failure message used for data-management actions whose error text would be noise
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Details are in the log.'**
  String get dataFailedGeneric;

  /// Clear cache confirmation message
  ///
  /// In en, this message translates to:
  /// **'This deletes {files} cached cover files and removes their references. Continue?'**
  String dataClearConfirmMessage(int files);

  /// Clear cache confirm button
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get dataClear;

  /// Art cache cleared message
  ///
  /// In en, this message translates to:
  /// **'Art cache cleared: {deleted} files deleted'**
  String dataArtCleared(int deleted);

  /// Clear cache failure message
  ///
  /// In en, this message translates to:
  /// **'Clear art cache failed: {error}'**
  String dataClearFailed(String error);

  /// Cache measurement failure
  ///
  /// In en, this message translates to:
  /// **'Failed to measure art cache: {error}'**
  String dataMeasureFailed(String error);

  /// Synced lyrics toggle label
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get lyricsSynced;

  /// Plain lyrics toggle label
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get lyricsPlain;

  /// Share song menu item
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get songShare;

  /// Share failure message
  ///
  /// In en, this message translates to:
  /// **'Could not share song: {error}'**
  String songShareFailed(String error);

  /// Fallback playlist name for M3U import
  ///
  /// In en, this message translates to:
  /// **'Imported playlist'**
  String get m3uImportedDefault;

  /// M3U import summary
  ///
  /// In en, this message translates to:
  /// **'Imported {added} of {total} songs into \"{name}\" ({missing} not found in library)'**
  String m3uImportSummary(int added, int total, String name, int missing);

  /// M3U import failure message
  ///
  /// In en, this message translates to:
  /// **'Import M3U failed: {error}'**
  String m3uImportFailed(String error);

  /// Import M3U chip button
  ///
  /// In en, this message translates to:
  /// **'Import M3U'**
  String get m3uImportButton;

  /// Listening streak label
  ///
  /// In en, this message translates to:
  /// **'Day streak'**
  String get dashStreak;

  /// Top genre this month label
  ///
  /// In en, this message translates to:
  /// **'Top genre this month'**
  String get dashTopGenreMonth;

  /// Badge shown when numbers come from cache
  ///
  /// In en, this message translates to:
  /// **'cached'**
  String get dashCached;

  /// Yearly recap section title
  ///
  /// In en, this message translates to:
  /// **'Yearly Recap'**
  String get recapTitle;

  /// Top artists this year label
  ///
  /// In en, this message translates to:
  /// **'Top artists this year'**
  String get recapTopArtists;

  /// Hint when no playlist exists for bulk add
  ///
  /// In en, this message translates to:
  /// **'Create a playlist first'**
  String get bulkCreatePlaylistFirst;

  /// Bulk action failure message
  ///
  /// In en, this message translates to:
  /// **'Action failed: {error}'**
  String bulkActionFailed(String error);

  /// Bulk favorite failure message
  ///
  /// In en, this message translates to:
  /// **'Failed to add favorites: {error}'**
  String bulkFavoriteFailed(String error);

  /// Bulk unfavorite failure message
  ///
  /// In en, this message translates to:
  /// **'Failed to update favorites: {error}'**
  String bulkUnfavoriteFailed(String error);

  /// Remove from favorites tooltip
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get bulkRemoveFavorite;

  /// Album sort title A-Z
  ///
  /// In en, this message translates to:
  /// **'Title A-Z'**
  String get albumSortTitleAZ;

  /// Album sort title Z-A
  ///
  /// In en, this message translates to:
  /// **'Title Z-A'**
  String get albumSortTitleZA;

  /// Album sort most songs
  ///
  /// In en, this message translates to:
  /// **'Most songs'**
  String get albumSortCountDesc;

  /// Album sort fewest songs
  ///
  /// In en, this message translates to:
  /// **'Fewest songs'**
  String get albumSortCountAsc;

  /// Save queue tooltip and dialog title
  ///
  /// In en, this message translates to:
  /// **'Save queue as playlist'**
  String get queueSaveTooltip;

  /// Playlist name field hint
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get queueSaveHint;

  /// Queue saved summary
  ///
  /// In en, this message translates to:
  /// **'Saved {added} of {total} songs to \"{name}\"'**
  String queueSaved(int added, int total, String name);

  /// Queue save failure message
  ///
  /// In en, this message translates to:
  /// **'Failed to save playlist: {error}'**
  String queueSaveFailed(String error);

  /// Bedtime timer mode
  ///
  /// In en, this message translates to:
  /// **'Bedtime'**
  String get bedtimeMode;

  /// Bedtime countdown hours minutes
  ///
  /// In en, this message translates to:
  /// **'{h}h {m}m'**
  String bedtimeCountdownHours(int h, int m);

  /// Bedtime countdown minutes seconds
  ///
  /// In en, this message translates to:
  /// **'{m}m {s}s'**
  String bedtimeCountdownMinutes(int m, int s);

  /// Bedtime countdown seconds
  ///
  /// In en, this message translates to:
  /// **'{s}s'**
  String bedtimeCountdownSeconds(int s);

  /// Bedtime stops-in label
  ///
  /// In en, this message translates to:
  /// **'Music stops in {countdown}'**
  String bedtimeStopsIn(String countdown);

  /// Bedtime limitation note
  ///
  /// In en, this message translates to:
  /// **'Only works while the app stays open'**
  String get bedtimeAppOpenNote;

  /// Bedtime must be in future
  ///
  /// In en, this message translates to:
  /// **'Pick a bedtime in the future'**
  String get bedtimePickFuture;

  /// Share recap tooltip
  ///
  /// In en, this message translates to:
  /// **'Share yearly recap as image'**
  String get recapShareTooltip;

  /// Recap share text
  ///
  /// In en, this message translates to:
  /// **'My yearly music recap'**
  String get recapShareText;

  /// Recap share failure
  ///
  /// In en, this message translates to:
  /// **'Failed to share recap image: {error}'**
  String recapShareFailed(String error);

  /// Duplicate song play failure
  ///
  /// In en, this message translates to:
  /// **'Could not play song: {error}'**
  String dupPlayFailed(String error);

  /// Delete selected duplicates dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete selected duplicates?'**
  String get dupDeleteTitle;

  /// Delete selected duplicates message
  ///
  /// In en, this message translates to:
  /// **'This will delete {count} songs from the library. One copy per group is kept.'**
  String dupDeleteMessage(int count);

  /// Removed duplicates summary
  ///
  /// In en, this message translates to:
  /// **'Removed {removed} of {total} selected songs'**
  String dupRemoved(int removed, int total);

  /// Delete failure message
  ///
  /// In en, this message translates to:
  /// **'Delete failed: {error}'**
  String dupDeleteFailed(String error);

  /// Remove all duplicates dialog title
  ///
  /// In en, this message translates to:
  /// **'Remove all duplicates?'**
  String get dupRemoveAllTitle;

  /// Remove all duplicates message
  ///
  /// In en, this message translates to:
  /// **'This will delete {extras} duplicate songs in {groups} groups. One copy per group is kept.'**
  String dupRemoveAllMessage(int extras, int groups);

  /// Removed all duplicates summary
  ///
  /// In en, this message translates to:
  /// **'Removed {removed} duplicate songs, kept {kept} originals'**
  String dupRemovedAll(int removed, int kept);

  /// Duplicate finder title
  ///
  /// In en, this message translates to:
  /// **'Duplicate Finder'**
  String get dupTitle;

  /// No duplicates empty state
  ///
  /// In en, this message translates to:
  /// **'No duplicates found'**
  String get dupEmpty;

  /// Duplicate summary label
  ///
  /// In en, this message translates to:
  /// **'{groups} duplicate groups, {extras} extra songs'**
  String dupSummary(int groups, int extras);

  /// Select extras button
  ///
  /// In en, this message translates to:
  /// **'Select extras'**
  String get dupSelectExtras;

  /// Selected count label
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String dupSelected(int count);

  /// Delete selected button
  ///
  /// In en, this message translates to:
  /// **'Delete selected'**
  String get dupDeleteSelected;

  /// Keep one badge
  ///
  /// In en, this message translates to:
  /// **'Keep 1'**
  String get dupKeepOne;

  /// Kept badge
  ///
  /// In en, this message translates to:
  /// **'Kept'**
  String get dupKept;

  /// Play tooltip
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get dupPlay;

  /// Group subtitle with artist and copy count
  ///
  /// In en, this message translates to:
  /// **'{artist} - {count} copies'**
  String dupCopies(String artist, int count);

  /// Remove all duplicates button
  ///
  /// In en, this message translates to:
  /// **'Remove duplicates, keep one per group'**
  String get dupRemoveAll;

  /// Cover refreshed confirmation
  ///
  /// In en, this message translates to:
  /// **'Cover refreshed'**
  String get artRefreshed;

  /// Cover refresh failure
  ///
  /// In en, this message translates to:
  /// **'Refresh failed: {error}'**
  String artRefreshFailed(String error);

  /// Bulk fetch stopped early
  ///
  /// In en, this message translates to:
  /// **'Stopped early: rate limited ({done}/{total})'**
  String artFetchStopped(int done, int total);

  /// Bulk fetch finished
  ///
  /// In en, this message translates to:
  /// **'Fetch finished ({done}/{total})'**
  String artFetchFinished(int done, int total);

  /// Bulk fetch failure
  ///
  /// In en, this message translates to:
  /// **'Fetch failed: {error}'**
  String artFetchFailed(String error);

  /// Missing covers title
  ///
  /// In en, this message translates to:
  /// **'Missing covers'**
  String get artMissingTitle;

  /// Fetch all button
  ///
  /// In en, this message translates to:
  /// **'Fetch all'**
  String get artFetchAll;

  /// All covers present empty state
  ///
  /// In en, this message translates to:
  /// **'All songs have covers'**
  String get artAllHaveCovers;

  /// Refetch cover tooltip
  ///
  /// In en, this message translates to:
  /// **'Refetch cover'**
  String get artRefetch;

  /// Move to folder dialog and menu
  ///
  /// In en, this message translates to:
  /// **'Move to folder'**
  String get plFolderMoveTo;

  /// New folder name hint
  ///
  /// In en, this message translates to:
  /// **'New folder name'**
  String get plFolderNewName;

  /// Remove from folder row
  ///
  /// In en, this message translates to:
  /// **'Remove from folder'**
  String get plFolderRemove;

  /// Move confirm button
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get plFolderMove;

  /// Rename folder row
  ///
  /// In en, this message translates to:
  /// **'Rename folder'**
  String get plFolderRename;

  /// Delete folder row
  ///
  /// In en, this message translates to:
  /// **'Delete folder'**
  String get plFolderDelete;

  /// Delete folder confirmation
  ///
  /// In en, this message translates to:
  /// **'Delete folder \"{folder}\"? {count} playlist(s) will become ungrouped.'**
  String plFolderDeleteConfirm(String folder, int count);

  /// Ungrouped section header
  ///
  /// In en, this message translates to:
  /// **'Ungrouped'**
  String get plFolderUngrouped;

  /// Duplicate finder entry title
  ///
  /// In en, this message translates to:
  /// **'Duplicate Finder'**
  String get dupFinderTitle;

  /// Duplicate group count
  ///
  /// In en, this message translates to:
  /// **'{count} duplicate groups'**
  String dupFinderCount(int count);

  /// Missing covers menu entry
  ///
  /// In en, this message translates to:
  /// **'Missing covers'**
  String get artMissingEntry;

  /// Export empty playlist message
  ///
  /// In en, this message translates to:
  /// **'Export M3U: playlist is empty'**
  String get m3uExportEmpty;

  /// Export success message
  ///
  /// In en, this message translates to:
  /// **'Exported M3U to {path}'**
  String m3uExported(String path);

  /// Export failure message
  ///
  /// In en, this message translates to:
  /// **'Export M3U failed: {error}'**
  String m3uExportFailed(String error);

  /// Export M3U menu and tooltip
  ///
  /// In en, this message translates to:
  /// **'Export M3U'**
  String get m3uExportMenu;

  /// Hourly chart title
  ///
  /// In en, this message translates to:
  /// **'Listening hours'**
  String get hourlyTitle;

  /// Peak hour label
  ///
  /// In en, this message translates to:
  /// **'Peak {hour}:00'**
  String hourlyPeak(String hour);

  /// Empty hourly chart text
  ///
  /// In en, this message translates to:
  /// **'No hourly data yet'**
  String get hourlyEmpty;

  /// Recent searches title
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get histRecent;

  /// Clear history label
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get histClear;

  /// Minimize player tooltip
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get playerMinimize;

  /// Repeat off tooltip
  ///
  /// In en, this message translates to:
  /// **'Repeat off'**
  String get playerRepeatOff;

  /// Repeat all tooltip
  ///
  /// In en, this message translates to:
  /// **'Repeat all'**
  String get playerRepeatAll;

  /// Repeat one tooltip
  ///
  /// In en, this message translates to:
  /// **'Repeat one'**
  String get playerRepeatOne;

  /// Playlist not found message
  ///
  /// In en, this message translates to:
  /// **'Could not find the new playlist. Please try again.'**
  String get queueNotFound;

  /// A-B dialog title
  ///
  /// In en, this message translates to:
  /// **'A-B repeat'**
  String get abTitle;

  /// A-B invalid hint
  ///
  /// In en, this message translates to:
  /// **'A must be before B and inside the song'**
  String get abHintInvalid;

  /// Set A button
  ///
  /// In en, this message translates to:
  /// **'Set A'**
  String get abSetA;

  /// Set B button
  ///
  /// In en, this message translates to:
  /// **'Set B'**
  String get abSetB;

  /// Clear A-B button
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get abClear;

  /// A-B done button
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get abDone;

  /// A-B hint set B
  ///
  /// In en, this message translates to:
  /// **'A set, now set B after A'**
  String get abHintSetB;

  /// A-B hint set A
  ///
  /// In en, this message translates to:
  /// **'Set A first'**
  String get abHintSetA;

  /// A-B hint B after A
  ///
  /// In en, this message translates to:
  /// **'B must be after A'**
  String get abHintBAfterA;

  /// A-B on confirmation
  ///
  /// In en, this message translates to:
  /// **'A-B repeat on: {a} - {b}'**
  String abOn(String a, String b);

  /// A-B off confirmation
  ///
  /// In en, this message translates to:
  /// **'A-B repeat off'**
  String get abOff;

  /// A-B button label
  ///
  /// In en, this message translates to:
  /// **'A-B'**
  String get abButton;

  /// A-B button tooltip
  ///
  /// In en, this message translates to:
  /// **'A-B repeat'**
  String get abTooltip;

  /// Active A-B segment marker
  ///
  /// In en, this message translates to:
  /// **'A-B {a} - {b}'**
  String abMarker(String a, String b);

  /// Bulk edit validation
  ///
  /// In en, this message translates to:
  /// **'Fill Genre or Artist first.'**
  String get bulkEditValidate;

  /// Bulk edit summary
  ///
  /// In en, this message translates to:
  /// **'Updated {ok} songs, {failed} failed.'**
  String bulkEditSummary(int ok, int failed);

  /// Bulk edit title
  ///
  /// In en, this message translates to:
  /// **'Bulk edit ({count} songs)'**
  String bulkEditTitle(int count);

  /// Bulk edit hint
  ///
  /// In en, this message translates to:
  /// **'Leave a field empty to keep its current value.'**
  String get bulkEditHint;

  /// Bulk edit genre label
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get bulkEditGenre;

  /// Bulk edit artist label
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get bulkEditArtist;

  /// Bulk edit applying
  ///
  /// In en, this message translates to:
  /// **'Applying...'**
  String get bulkEditApplying;

  /// Bulk edit apply button
  ///
  /// In en, this message translates to:
  /// **'Apply to all'**
  String get bulkEditApply;

  /// Display settings section
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get dispSection;

  /// Text scale label
  ///
  /// In en, this message translates to:
  /// **'Text scale'**
  String get dispTextScale;

  /// Small text option
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get dispSmall;

  /// Normal text option
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get dispNormal;

  /// Large text option
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get dispLarge;

  /// Extra large text option
  ///
  /// In en, this message translates to:
  /// **'Extra large'**
  String get dispExtraLarge;

  /// Shuffle favorites shortcut
  ///
  /// In en, this message translates to:
  /// **'Shuffle Favorites'**
  String get shortcutShuffle;

  /// Continue listening shortcut
  ///
  /// In en, this message translates to:
  /// **'Continue Listening'**
  String get shortcutContinue;

  /// No merge source message
  ///
  /// In en, this message translates to:
  /// **'No other playlists to merge from.'**
  String get mergeNoOthers;

  /// Merge source picker title
  ///
  /// In en, this message translates to:
  /// **'Merge from...'**
  String get mergeFrom;

  /// Merge menu item
  ///
  /// In en, this message translates to:
  /// **'Merge...'**
  String get mergeMenu;

  /// Merge summary message
  ///
  /// In en, this message translates to:
  /// **'Merged {added} songs from \"{source}\" into \"{target}\" ({skipped} already present).'**
  String mergeSummary(int added, String source, String target, int skipped);

  /// Merge failure message
  ///
  /// In en, this message translates to:
  /// **'Merge failed: {error}'**
  String mergeFailed(String error);

  /// Clear up next dialog title
  ///
  /// In en, this message translates to:
  /// **'Clear up next?'**
  String get queueClearTitle;

  /// Clear up next message
  ///
  /// In en, this message translates to:
  /// **'Remove {count} song(s) after the current song? The current song is kept.'**
  String queueClearMessage(int count);

  /// Clear confirm button
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get queueClearAction;

  /// Cleared up next message
  ///
  /// In en, this message translates to:
  /// **'Cleared {count} song(s) from Up Next'**
  String queueCleared(int count);

  /// Clear up next tooltip
  ///
  /// In en, this message translates to:
  /// **'Clear up next'**
  String get queueClearTooltip;

  /// Crossfade duration label
  ///
  /// In en, this message translates to:
  /// **'Crossfade duration: {seconds}s'**
  String xfDuration(int seconds);

  /// Material You option title
  ///
  /// In en, this message translates to:
  /// **'Material You'**
  String get materialYouTitle;

  /// Material You option subtitle
  ///
  /// In en, this message translates to:
  /// **'Follow the system accent colors (Android 12+)'**
  String get materialYouSubtitle;

  /// AMOLED option title
  ///
  /// In en, this message translates to:
  /// **'AMOLED black'**
  String get amoledTitle;

  /// AMOLED option subtitle
  ///
  /// In en, this message translates to:
  /// **'Pure black background for the dark theme'**
  String get amoledSubtitle;

  /// Lyrics refreshed confirmation
  ///
  /// In en, this message translates to:
  /// **'Lyrics refreshed'**
  String get lyrRefreshed;

  /// Lyrics refresh failure
  ///
  /// In en, this message translates to:
  /// **'Lyrics refresh failed: {error}'**
  String lyrRefreshFailed(String error);

  /// Lyrics fetch stopped early
  ///
  /// In en, this message translates to:
  /// **'Stopped early: rate limited ({done}/{total})'**
  String lyrFetchStopped(int done, int total);

  /// Lyrics fetch finished
  ///
  /// In en, this message translates to:
  /// **'Fetch finished ({done}/{total})'**
  String lyrFetchFinished(int done, int total);

  /// Lyrics fetch failure
  ///
  /// In en, this message translates to:
  /// **'Lyrics fetch failed: {error}'**
  String lyrFetchFailed(String error);

  /// Missing lyrics title
  ///
  /// In en, this message translates to:
  /// **'Missing lyrics'**
  String get lyrMissingTitle;

  /// Fetch all button
  ///
  /// In en, this message translates to:
  /// **'Fetch all'**
  String get lyrFetchAll;

  /// All lyrics present empty state
  ///
  /// In en, this message translates to:
  /// **'All songs have lyrics'**
  String get lyrAllHave;

  /// Refetch lyrics tooltip
  ///
  /// In en, this message translates to:
  /// **'Refetch lyrics'**
  String get lyrRefetch;

  /// Missing lyrics menu entry
  ///
  /// In en, this message translates to:
  /// **'Missing lyrics'**
  String get missLyricsEntry;

  /// Bulk edit tooltip
  ///
  /// In en, this message translates to:
  /// **'Bulk edit'**
  String get bulkEditAction;

  /// Select all rows tooltip
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get librarySelectAll;

  /// Clear selection tooltip
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get libraryClearSelection;

  /// Jump to playing song button
  ///
  /// In en, this message translates to:
  /// **'Jump to playing song'**
  String get libraryJumpPlaying;

  /// Playback speed label
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get playerSpeed;

  /// Playback pitch label
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get playerPitch;

  /// Reset speed and pitch
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get playerSpeedPitchReset;

  /// Smart shuffle option title
  ///
  /// In en, this message translates to:
  /// **'Smart shuffle'**
  String get settingsSmartShuffle;

  /// Smart shuffle subtitle
  ///
  /// In en, this message translates to:
  /// **'Play rarely played and long unplayed songs first'**
  String get settingsSmartShuffleSubtitle;

  /// Daily sleep schedule title
  ///
  /// In en, this message translates to:
  /// **'Daily schedule'**
  String get sleepDailySchedule;

  /// Daily sleep schedule subtitle
  ///
  /// In en, this message translates to:
  /// **'Auto start a 30 minute sleep timer every day'**
  String get sleepDailyScheduleSubtitle;

  /// Set daily schedule time button
  ///
  /// In en, this message translates to:
  /// **'Set time'**
  String get sleepDailyScheduleSetTime;

  /// Daily sleep schedule hint
  ///
  /// In en, this message translates to:
  /// **'Starts the timer only when the app is open'**
  String get sleepDailyScheduleHint;

  /// Web search failure message
  ///
  /// In en, this message translates to:
  /// **'Could not open the browser'**
  String get editLyricsSearchOpenFailed;

  /// Select all limit message
  ///
  /// In en, this message translates to:
  /// **'Too many songs to select all at once. Select up to {limit} songs.'**
  String librarySelectAllTooMany(int limit);

  /// Partial playlist add message
  ///
  /// In en, this message translates to:
  /// **'Added {added} of {total} songs to {name}, {failed} failed.'**
  String libraryPartialAddedToPlaylist(
      int added, int total, String name, int failed);

  /// Bulk favorites added message
  ///
  /// In en, this message translates to:
  /// **'{count} songs added to favorites'**
  String libraryFavoritesAdded(int count);

  /// History cleanup option title
  ///
  /// In en, this message translates to:
  /// **'Clean up listening history'**
  String get historyCleanupTitle;

  /// History cleanup subtitle
  ///
  /// In en, this message translates to:
  /// **'Delete old listening history older than 12 months and cap the total rows'**
  String get historyCleanupSubtitle;

  /// History cleanup dialog title
  ///
  /// In en, this message translates to:
  /// **'Delete old listening history?'**
  String get historyCleanupDialogTitle;

  /// History cleanup dialog message
  ///
  /// In en, this message translates to:
  /// **'Listening history older than 12 months will be deleted, and the oldest rows will be removed until at most 200,000 rows remain. Dashboard totals such as Total listened and Top songs are based on this history, so those numbers will go down.'**
  String get historyCleanupMessage;

  /// History cleanup confirm button
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get historyCleanupAction;

  /// History cleanup result
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} history rows'**
  String historyCleanupDone(int count);

  /// History cleanup failure
  ///
  /// In en, this message translates to:
  /// **'History cleanup failed: {error}'**
  String historyCleanupFailed(String error);

  /// Rescan skipped due to rate limit
  ///
  /// In en, this message translates to:
  /// **'Fetch skipped, too many requests. Try again in a minute.'**
  String get editMetadataRescanRateLimited;

  /// History play failure
  ///
  /// In en, this message translates to:
  /// **'Could not play this song: {error}'**
  String historyPlayFailed(String error);

  /// Lyric offset control label
  ///
  /// In en, this message translates to:
  /// **'Lyric timing'**
  String get playerLyricTiming;

  /// Shift lyrics earlier tooltip
  ///
  /// In en, this message translates to:
  /// **'Shift lyrics 100 ms earlier'**
  String get playerLyricTimingEarlier;

  /// Shift lyrics later tooltip
  ///
  /// In en, this message translates to:
  /// **'Shift lyrics 100 ms later'**
  String get playerLyricTimingLater;

  /// Equalizer active status
  ///
  /// In en, this message translates to:
  /// **'EQ active'**
  String get eqActive;

  /// Equalizer unavailable status
  ///
  /// In en, this message translates to:
  /// **'EQ unavailable on this device'**
  String get eqUnavailable;

  /// Spelling suggestion
  ///
  /// In en, this message translates to:
  /// **'Did you mean \"{suggestion}\"?'**
  String searchDidYouMean(String suggestion);

  /// Button that opens the system equalizer app for this session
  ///
  /// In en, this message translates to:
  /// **'Open system equalizer'**
  String get eqOpenSystem;

  /// Subtitle for the system equalizer button
  ///
  /// In en, this message translates to:
  /// **'Opens Wavelet or the phone equalizer; falls back to the in-app one'**
  String get eqOpenSystemSubtitle;

  /// Title of the bottom sheet shown when no system equalizer exists
  ///
  /// In en, this message translates to:
  /// **'In-app equalizer'**
  String get eqInAppTitle;

  /// Subtitle of the in-app equalizer bottom sheet
  ///
  /// In en, this message translates to:
  /// **'No equalizer app was found on this phone, so the in-app equalizer is shown instead.'**
  String get eqInAppSubtitle;

  /// Shown when no system equalizer panel can be opened
  ///
  /// In en, this message translates to:
  /// **'No equalizer app found. Install Wavelet or use the built-in presets.'**
  String get eqNoSystemEqualizer;

  /// Header for the donation section in About
  ///
  /// In en, this message translates to:
  /// **'Support Swara'**
  String get donateTitle;

  /// Subtitle for the donation section
  ///
  /// In en, this message translates to:
  /// **'Swara is free, offline, and ad-free. Even the smallest donation keeps it that way.'**
  String get donateSubtitle;

  /// GitHub Sponsors link
  ///
  /// In en, this message translates to:
  /// **'GitHub Sponsors'**
  String get donateGithub;

  /// Saweria tip jar link
  ///
  /// In en, this message translates to:
  /// **'Saweria'**
  String get donateSaweria;

  /// SociaBuzz tip jar link
  ///
  /// In en, this message translates to:
  /// **'SociaBuzz'**
  String get donateSociabuzz;

  /// BagiBagi tip jar link
  ///
  /// In en, this message translates to:
  /// **'BagiBagi'**
  String get donateBagibagi;

  /// Shown while the update check is running
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get settingsUpdateChecking;

  /// Shown when no newer release exists
  ///
  /// In en, this message translates to:
  /// **'Swara is up to date'**
  String get settingsUpToDate;

  /// Title of the update available dialog
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get settingsUpdateAvailableTitle;

  /// Body of the update available dialog
  ///
  /// In en, this message translates to:
  /// **'Swara {version} is available (you have {current}). Download and install now?'**
  String settingsUpdateAvailableBody(String version, String current);

  /// Title of the update download progress dialog
  ///
  /// In en, this message translates to:
  /// **'Downloading update…'**
  String get settingsUpdateDownloading;

  /// Shown when the update check request fails
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates. Check your connection.'**
  String get settingsUpdateCheckFailed;

  /// Shown when the update download fails
  ///
  /// In en, this message translates to:
  /// **'Update failed. Check your connection and try again.'**
  String get settingsUpdateFailed;

  /// Shown when the package installer cannot start
  ///
  /// In en, this message translates to:
  /// **'Could not open the installer. Allow installing from unknown sources for Swara.'**
  String get settingsUpdateInstallFailed;

  /// Shown before installing an update that cannot be verified against the publisher digest
  ///
  /// In en, this message translates to:
  /// **'Update not verified'**
  String get settingsUpdateUnverifiedTitle;

  /// Body of the unverified install confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Swara could not confirm this download. The update may not have come from the official source. Install anyway?'**
  String get settingsUpdateUnverifiedBody;

  /// Confirm installing an unverified update
  ///
  /// In en, this message translates to:
  /// **'Install anyway'**
  String get settingsUpdateUnverifiedInstall;

  /// Shown when the SHA-256 digest of the downloaded update APK does not match the publisher digest
  ///
  /// In en, this message translates to:
  /// **'The downloaded update did not match the official build and was deleted. Try again.'**
  String get settingsUpdateDigestMismatch;

  /// Dismiss the update dialog button
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get settingsLater;

  /// Confirm update button
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get settingsUpdate;

  /// Tooltip of the refresh button in About
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get settingsCheckForUpdate;

  /// Message shown when the saved playback session cannot be restored
  ///
  /// In en, this message translates to:
  /// **'Could not restore playback. Pick a song to start.'**
  String get coreRestoreFailed;

  /// Title of the loudness normalization switch
  ///
  /// In en, this message translates to:
  /// **'Loudness normalization'**
  String get loudnessNormalization;

  /// Subtitle of the loudness normalization switch
  ///
  /// In en, this message translates to:
  /// **'Lift quiet passages with the system loudness DSP'**
  String get loudnessNormalizationSubtitle;

  /// Button in the backup export dialog that saves the JSON to a file
  ///
  /// In en, this message translates to:
  /// **'Save to file'**
  String get dataSaveToFile;

  /// Settings row showing when the last backup was exported
  ///
  /// In en, this message translates to:
  /// **'Last export'**
  String get dataLastExport;

  /// Subtitle shown when no backup has been exported yet
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get dataNever;

  /// Message after a backup was written to a file
  ///
  /// In en, this message translates to:
  /// **'Backup saved to {path}'**
  String dataBackupSaved(String path);

  /// Tooltip of the shuffle button on the player screen
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get playerShuffle;

  /// Tooltip of the main play/pause button
  ///
  /// In en, this message translates to:
  /// **'Play or pause'**
  String get playerPlayPause;

  /// Accessibility label of the alphabet scrollbar
  ///
  /// In en, this message translates to:
  /// **'A to Z jump bar'**
  String get aZIndex;

  /// Tooltip of an icon-only overflow menu button
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get moreOptions;

  /// Semantics label of the album art tap that opens synced lyrics
  ///
  /// In en, this message translates to:
  /// **'View lyrics'**
  String get playerViewLyrics;

  /// Button that saves the current EQ curve as a named preset
  ///
  /// In en, this message translates to:
  /// **'Save preset'**
  String get eqPresetSave;

  /// Label above the list of saved EQ presets
  ///
  /// In en, this message translates to:
  /// **'My presets'**
  String get eqPresetMyPresets;

  /// Hint for the named EQ preset dialog
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get eqPresetName;

  /// Validation message for an empty EQ preset name
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get eqPresetNameEmpty;

  /// Message when the saved EQ preset limit is reached
  ///
  /// In en, this message translates to:
  /// **'Maximum of 12 presets reached'**
  String get eqPresetLimit;

  /// Menu item to rename a saved EQ preset
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get eqPresetRename;

  /// Menu item to delete a saved EQ preset
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get eqPresetDelete;

  /// Button that imports a backup from a saved JSON file
  ///
  /// In en, this message translates to:
  /// **'From file'**
  String get dataImportFile;

  /// Title of the hint about Swara's Quick Settings tile
  ///
  /// In en, this message translates to:
  /// **'Quick Settings tile'**
  String get settingsQuickTile;

  /// Subtitle explaining how to add the Quick Settings tile
  ///
  /// In en, this message translates to:
  /// **'Add Swara in the Quick Settings edit mode for one-swipe play and pause'**
  String get settingsQuickTileSubtitle;

  /// Message after the install-unknown-apps grant screen was opened
  ///
  /// In en, this message translates to:
  /// **'Allow installing apps, then retry'**
  String get settingsUpdateInstallPermission;

  /// Snackbar action that retries installing the already downloaded APK
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get settingsUpdateRetryInstall;

  /// Label of the notification action that starts a 15 minute sleep timer
  ///
  /// In en, this message translates to:
  /// **'Sleep in 15 min'**
  String get notificationSleep15;

  /// Label of the notification action that toggles the current song's favorite state
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get notificationFavorite;

  /// Search filter that matches stored lyrics
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get searchFilterLyrics;

  /// Label of the shuffle action in the media notification
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get notificationShuffle;

  /// Label of the repeat action in the media notification
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get notificationRepeat;

  /// Title of the per-song or per-folder playback settings sheet
  ///
  /// In en, this message translates to:
  /// **'Playback settings'**
  String get playbackSettingsTitle;

  /// Subtitle when editing song playback settings
  ///
  /// In en, this message translates to:
  /// **'Applied to this song only'**
  String get playbackSettingsSongSubtitle;

  /// Subtitle when editing folder playback defaults
  ///
  /// In en, this message translates to:
  /// **'Inherited by songs in this folder'**
  String get playbackSettingsFolderSubtitle;

  /// Label of the per-song volume trim slider
  ///
  /// In en, this message translates to:
  /// **'Volume trim'**
  String get playbackSettingsGain;

  /// Label of the intro skip slider
  ///
  /// In en, this message translates to:
  /// **'Skip intro'**
  String get playbackSettingsSkipIntro;

  /// Label of the outro skip slider
  ///
  /// In en, this message translates to:
  /// **'Skip outro'**
  String get playbackSettingsSkipOutro;

  /// Confirmation after saving playback settings
  ///
  /// In en, this message translates to:
  /// **'Playback settings saved'**
  String get playbackSettingsSaved;

  /// Button that removes the override and inherits defaults
  ///
  /// In en, this message translates to:
  /// **'Inherit'**
  String get playbackSettingsReset;

  /// Smart playlist order by title ascending
  ///
  /// In en, this message translates to:
  /// **'Title A-Z'**
  String get smartOrderTitleAsc;

  /// Smart playlist order by title descending
  ///
  /// In en, this message translates to:
  /// **'Title Z-A'**
  String get smartOrderTitleDesc;

  /// Smart playlist order by newest added
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get smartOrderNewest;

  /// Smart playlist order by oldest last played
  ///
  /// In en, this message translates to:
  /// **'Least recent'**
  String get smartOrderLeastRecent;

  /// Smart playlist order by most recently played
  ///
  /// In en, this message translates to:
  /// **'Most recent'**
  String get smartOrderMostRecent;

  /// Smart playlist order that rotates daily
  ///
  /// In en, this message translates to:
  /// **'Daily mix'**
  String get smartOrderDailyMix;

  /// Heading of the metadata change history list
  ///
  /// In en, this message translates to:
  /// **'Metadata history'**
  String get metadataHistoryTitle;

  /// Short label showing a song database id
  ///
  /// In en, this message translates to:
  /// **'Song #{id}'**
  String songIdLabel(int id);

  /// Label of the artist profile gain field
  ///
  /// In en, this message translates to:
  /// **'Gain (dB)'**
  String get artistProfileGain;

  /// Label of the artist profile skip start field in seconds
  ///
  /// In en, this message translates to:
  /// **'Skip start (seconds)'**
  String get artistProfileSkipStart;

  /// Label of the artist profile skip end field in seconds
  ///
  /// In en, this message translates to:
  /// **'Skip end (seconds)'**
  String get artistProfileSkipEnd;

  /// Subtitle of the batch rename tools entry
  ///
  /// In en, this message translates to:
  /// **'Rename, package, missing files, history'**
  String get toolsRenameSubtitle;

  /// Label of one home screen widget instance
  ///
  /// In en, this message translates to:
  /// **'Widget #{id}'**
  String widgetInstanceLabel(int id);

  /// Label before the Spotify redirect URI value
  ///
  /// In en, this message translates to:
  /// **'Redirect URI: '**
  String get spotifyRedirectUriLabel;

  /// Settings entry for media notification access
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotifications;

  /// Explanation of the notification permission setting
  ///
  /// In en, this message translates to:
  /// **'Show playback controls in the notification shade'**
  String get settingsNotificationsSubtitle;

  /// Button that imports a local LRC sidecar file
  ///
  /// In en, this message translates to:
  /// **'Import .lrc file'**
  String get editLyricsImportLrc;

  /// Button that shares the stored synced lyrics as an LRC file
  ///
  /// In en, this message translates to:
  /// **'Share .lrc file'**
  String get editLyricsShareLrc;

  /// Confirmation after importing an LRC file
  ///
  /// In en, this message translates to:
  /// **'Imported {count} timed lines'**
  String editLyricsLrcImported(int count);

  /// Error when an imported LRC file exceeds the size cap
  ///
  /// In en, this message translates to:
  /// **'The .lrc file is too large'**
  String get editLyricsLrcTooLarge;

  /// Dashboard section with albums ranked by listening time
  ///
  /// In en, this message translates to:
  /// **'Top albums'**
  String get dashboardTopAlbums;

  /// Player button that opens saved positions for the current song
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get playerBookmarks;

  /// Action that stores the current playhead as a bookmark
  ///
  /// In en, this message translates to:
  /// **'Save current position'**
  String get playerBookmarkSave;

  /// Confirmation after saving a bookmark
  ///
  /// In en, this message translates to:
  /// **'Bookmark saved'**
  String get playerBookmarkSaved;

  /// Message when the per song bookmark cap is reached
  ///
  /// In en, this message translates to:
  /// **'Bookmark limit reached'**
  String get playerBookmarkLimit;

  /// Empty state for the bookmark sheet
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get playerBookmarkEmpty;

  /// Confirmation after saving a backup through the system file picker
  ///
  /// In en, this message translates to:
  /// **'Backup saved as {fileName}'**
  String dataBackupSavedSaf(String fileName);

  /// Summary of a v3 backup import with stable song identity
  ///
  /// In en, this message translates to:
  /// **'Songs matched {songs}, metadata {metadata}, lyrics {lyrics}, synced {synced}, bookmarks {bookmarks}'**
  String dataImportDoneV3(
      int songs, int metadata, int lyrics, int synced, int bookmarks);

  /// Skipped counts of a v3 backup import
  ///
  /// In en, this message translates to:
  /// **'Unmatched songs {unmatched}, skipped bookmarks {bookmarks}'**
  String dataImportSkippedV3(int unmatched, int bookmarks);

  /// Button that clears the saved lyric timing correction
  ///
  /// In en, this message translates to:
  /// **'Reset timing correction'**
  String get playerLyricTimingReset;

  /// Action that renames a saved bookmark label
  ///
  /// In en, this message translates to:
  /// **'Rename bookmark'**
  String get playerBookmarkRename;

  /// Message when a bookmark sheet is used after the track changed
  ///
  /// In en, this message translates to:
  /// **'The song changed, bookmark not saved'**
  String get playerBookmarkSongChanged;

  /// Android Auto browse category for playlists
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get autoBrowsePlaylists;

  /// One-time note shown before an in-app update while users move to the pinned signing key
  ///
  /// In en, this message translates to:
  /// **'Back up your data first, uninstall this app, install the current release from GitHub Releases, then restore your backup. Later in-app updates will install directly'**
  String get updateSignatureOnceHint;

  /// Message when the OS refuses a real file rename and only the database title is updated
  ///
  /// In en, this message translates to:
  /// **'Only the title was changed: {error}'**
  String songOptionsRenameFileOnlyTitle(String error);

  /// Message after a file rename whose database update failed but the library was reloaded
  ///
  /// In en, this message translates to:
  /// **'The file was renamed but the library update failed; the library was reloaded to repair it'**
  String get songOptionsRenameRepairFailed;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Local snapshots'**
  String get dataSnapshotsSection;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Take a snapshot now'**
  String get dataSnapshotCreate;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'No snapshots yet'**
  String get dataSnapshotEmpty;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Saved {date} ({size})'**
  String dataSnapshotItem(String date, String size);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get dataSnapshotRestore;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Restore snapshot'**
  String get dataSnapshotRestoreTitle;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Restore the snapshot from {date}? Current data is kept; nothing is overwritten.'**
  String dataSnapshotRestoreMessage(String date);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Snapshot restored'**
  String get dataSnapshotRestored;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Delete snapshot'**
  String get dataSnapshotDelete;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Snapshot deleted'**
  String get dataSnapshotDeleted;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Snapshot failed: {error}'**
  String dataSnapshotFailed(String error);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Please confirm'**
  String get destructiveConfirmTitle;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'{what} will be removed. This cannot be undone.'**
  String destructiveConfirmMessage(String what);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'{what} will be overwritten. This cannot be undone.'**
  String destructiveUpdateMessage(String what);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Delete old snapshots'**
  String get dataSnapshotPruneTitle;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Delete {count} oldest snapshots? The newest five are kept.'**
  String dataSnapshotPruneMessage(int count);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist?'**
  String get playlistRemoveConfirmTitle;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Remove \"{title}\" from this playlist? The song stays in your library.'**
  String playlistRemoveConfirmMessage(String title);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Restore local snapshot?'**
  String get dataSnapshotAutoTitle;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'A snapshot from {date} was found. Restore it into this empty library?'**
  String dataSnapshotAutoMessage(String date);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get dataSnapshotAutoAccept;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get dataSnapshotAutoDecline;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Also write tags to the music file'**
  String get editMetadataWriteToFile;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Tags saved to the library and the file'**
  String get editMetadataTagsWritten;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Tags saved to the library only: {error}'**
  String editMetadataTagsDbOnly(String error);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'New smart playlist'**
  String get smartPlaylistNew;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Edit rule'**
  String get smartPlaylistEditRule;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Refresh playlist'**
  String get smartPlaylistRefresh;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Playlist rules'**
  String get smartRuleTitle;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Match all'**
  String get smartRuleMatchAll;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Match any'**
  String get smartRuleMatchAny;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Field'**
  String get smartRuleField;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Condition'**
  String get smartRuleOp;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get smartRuleValue;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get smartRuleDays;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Limit'**
  String get smartRuleLimit;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Add condition'**
  String get smartRuleAdd;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get smartRuleRemove;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Invalid rule'**
  String get smartRuleInvalid;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'{count} condition(s)'**
  String smartRuleSummary(int count);

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get smartFieldTitle;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get smartFieldArtist;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get smartFieldAlbum;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get smartFieldGenre;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get smartFieldFavorite;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Play count'**
  String get smartFieldPlayCount;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Last played'**
  String get smartFieldLastPlayed;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Date added'**
  String get smartFieldAddedAt;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get smartFieldDuration;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Contains'**
  String get smartOpContains;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Equals'**
  String get smartOpEquals;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Starts with'**
  String get smartOpStartsWith;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Does not contain'**
  String get smartOpNotContains;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Is true'**
  String get smartOpIsTrue;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Is false'**
  String get smartOpIsFalse;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Is empty'**
  String get smartOpIsNull;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Is set'**
  String get smartOpIsNotNull;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Before days ago'**
  String get smartOpBeforeDays;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'After days ago'**
  String get smartOpAfterDays;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Equals'**
  String get smartOpEq;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Not equals'**
  String get smartOpNeq;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Greater than'**
  String get smartOpGt;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'At least'**
  String get smartOpGte;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Less than'**
  String get smartOpLt;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'At most'**
  String get smartOpLte;

  /// English locale string
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get smartRuleName;

  /// Message when a snapshot is requested on an empty library
  ///
  /// In en, this message translates to:
  /// **'There are no songs to snapshot yet'**
  String get dataSnapshotLibraryEmpty;

  /// Android Auto browse category for recently played songs
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get autoBrowseRecent;

  /// Share import message
  ///
  /// In en, this message translates to:
  /// **'Imported {count} song(s)'**
  String shareImportImported(int count);

  /// Share import message
  ///
  /// In en, this message translates to:
  /// **'Skipped {count} duplicate(s)'**
  String shareImportSkipped(int count);

  /// Share import message
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String shareImportFailed(String error);

  /// No description provided for @eqToneEffects.
  ///
  /// In en, this message translates to:
  /// **'Tone effects'**
  String get eqToneEffects;

  /// No description provided for @eqBass.
  ///
  /// In en, this message translates to:
  /// **'Bass boost'**
  String get eqBass;

  /// No description provided for @eqSpatial.
  ///
  /// In en, this message translates to:
  /// **'Spatial'**
  String get eqSpatial;

  /// No description provided for @eqReverb.
  ///
  /// In en, this message translates to:
  /// **'Reverb'**
  String get eqReverb;

  /// No description provided for @eqReverbOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get eqReverbOff;

  /// No description provided for @eqReverbRoom.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get eqReverbRoom;

  /// No description provided for @eqReverbHall.
  ///
  /// In en, this message translates to:
  /// **'Hall'**
  String get eqReverbHall;

  /// No description provided for @eqReverbPlate.
  ///
  /// In en, this message translates to:
  /// **'Plate'**
  String get eqReverbPlate;

  /// No description provided for @settingsSkipSilence.
  ///
  /// In en, this message translates to:
  /// **'Skip silence'**
  String get settingsSkipSilence;

  /// No description provided for @settingsSkipSilenceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Jump over silent stretches while playing'**
  String get settingsSkipSilenceSubtitle;

  /// No description provided for @dupMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get dupMerge;

  /// No description provided for @dupMergeTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge duplicates'**
  String get dupMergeTitle;

  /// No description provided for @dupMergeMessage.
  ///
  /// In en, this message translates to:
  /// **'Merge {count} copies into \"{title}\"? Playlists, history, favorites and lyrics are combined, and the other copies move to the trash.'**
  String dupMergeMessage(int count, String title);

  /// No description provided for @dupMerged.
  ///
  /// In en, this message translates to:
  /// **'Merged {count} copies'**
  String dupMerged(int count);

  /// No description provided for @songStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get songStats;

  /// No description provided for @songStatsPlays.
  ///
  /// In en, this message translates to:
  /// **'{count} plays'**
  String songStatsPlays(int count);

  /// No description provided for @songStatsTime.
  ///
  /// In en, this message translates to:
  /// **'Listened for {time}'**
  String songStatsTime(String time);

  /// No description provided for @songStatsLast.
  ///
  /// In en, this message translates to:
  /// **'Last played {date}'**
  String songStatsLast(String date);

  /// No description provided for @songStatsNone.
  ///
  /// In en, this message translates to:
  /// **'No listening history yet'**
  String get songStatsNone;

  /// No description provided for @songStatsDaily.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get songStatsDaily;

  /// No description provided for @playlistCoverMenu.
  ///
  /// In en, this message translates to:
  /// **'Change cover'**
  String get playlistCoverMenu;

  /// No description provided for @playlistCoverResetMenu.
  ///
  /// In en, this message translates to:
  /// **'Reset cover'**
  String get playlistCoverResetMenu;

  /// No description provided for @playlistCoverUpdated.
  ///
  /// In en, this message translates to:
  /// **'Cover updated'**
  String get playlistCoverUpdated;

  /// No description provided for @playlistNoArt.
  ///
  /// In en, this message translates to:
  /// **'No song in this playlist has artwork'**
  String get playlistNoArt;

  /// No description provided for @dbNewerVersion.
  ///
  /// In en, this message translates to:
  /// **'This library was saved by a newer version of Swara (database v{dbVersion}, this build supports v{appVersion}). Update the app to open it.'**
  String dbNewerVersion(String dbVersion, String appVersion);

  /// Player and sleep control: karaoke
  ///
  /// In en, this message translates to:
  /// **'Karaoke mode'**
  String get karaoke;

  /// Player and sleep control: sleepAlbum
  ///
  /// In en, this message translates to:
  /// **'Until album ends'**
  String get sleepAlbum;

  /// Player and sleep control: sleepPlaylist
  ///
  /// In en, this message translates to:
  /// **'Until playlist ends'**
  String get sleepPlaylist;

  /// Player and sleep control: notificationRewind
  ///
  /// In en, this message translates to:
  /// **'Rewind 10 seconds'**
  String get notificationRewind;

  /// Player and sleep control: notificationForward
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get notificationForward;

  /// Player editor and EQ: artistProfile
  ///
  /// In en, this message translates to:
  /// **'Artist profile'**
  String get artistProfile;

  /// Player editor and EQ: eqProfileForFolder
  ///
  /// In en, this message translates to:
  /// **'Use for folder {name}'**
  String eqProfileForFolder(String name);

  /// Player editor and EQ: eqProfileForGenre
  ///
  /// In en, this message translates to:
  /// **'Use for genre {name}'**
  String eqProfileForGenre(String name);

  /// Player editor and EQ: eqProfileNoSong
  ///
  /// In en, this message translates to:
  /// **'Play a song first to create a profile'**
  String get eqProfileNoSong;

  /// Player editor and EQ: eqProfileSaved
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get eqProfileSaved;

  /// Player editor and EQ: eqProfiles
  ///
  /// In en, this message translates to:
  /// **'Folder and genre profiles'**
  String get eqProfiles;

  /// Player editor and EQ: eqProfilesSubtitle
  ///
  /// In en, this message translates to:
  /// **'Apply an EQ profile automatically when a song starts'**
  String get eqProfilesSubtitle;

  /// Player editor and EQ: freshnessWeight
  ///
  /// In en, this message translates to:
  /// **'Freshness weight'**
  String get freshnessWeight;

  /// Player editor and EQ: lrcEditLine
  ///
  /// In en, this message translates to:
  /// **'Edit line'**
  String get lrcEditLine;

  /// Player editor and EQ: lrcEditor
  ///
  /// In en, this message translates to:
  /// **'LRC editor'**
  String get lrcEditor;

  /// Player editor and EQ: lrcEmpty
  ///
  /// In en, this message translates to:
  /// **'No lines yet'**
  String get lrcEmpty;

  /// Player editor and EQ: lrcNudgeBack
  ///
  /// In en, this message translates to:
  /// **'0.1s earlier'**
  String get lrcNudgeBack;

  /// Player editor and EQ: lrcNudgeForward
  ///
  /// In en, this message translates to:
  /// **'0.1s later'**
  String get lrcNudgeForward;

  /// Player editor and EQ: lrcPlayToSync
  ///
  /// In en, this message translates to:
  /// **'Play this song to sync its lines'**
  String get lrcPlayToSync;

  /// Player editor and EQ: lrcShiftBack
  ///
  /// In en, this message translates to:
  /// **'Shift all -0.1s'**
  String get lrcShiftBack;

  /// Player editor and EQ: lrcShiftForward
  ///
  /// In en, this message translates to:
  /// **'Shift all +0.1s'**
  String get lrcShiftForward;

  /// Player editor and EQ: lrcTextHint
  ///
  /// In en, this message translates to:
  /// **'Line text'**
  String get lrcTextHint;

  /// Player editor and EQ: lrcTimeHint
  ///
  /// In en, this message translates to:
  /// **'mm:ss.cc'**
  String get lrcTimeHint;

  /// Player editor and EQ: lrcTimeInvalid
  ///
  /// In en, this message translates to:
  /// **'Use mm:ss.cc'**
  String get lrcTimeInvalid;

  /// Player editor and EQ: rarityWeight
  ///
  /// In en, this message translates to:
  /// **'Rarity weight'**
  String get rarityWeight;

  /// Player editor and EQ: rememberPosition
  ///
  /// In en, this message translates to:
  /// **'Remember song position'**
  String get rememberPosition;

  /// Player editor and EQ: rememberPositionSubtitle
  ///
  /// In en, this message translates to:
  /// **'Continue each song from where it stopped'**
  String get rememberPositionSubtitle;

  /// Player editor and EQ: replayGain
  ///
  /// In en, this message translates to:
  /// **'ReplayGain'**
  String get replayGain;

  /// Player editor and EQ: replayGainSubtitle
  ///
  /// In en, this message translates to:
  /// **'Pull loud songs down to the tagged gain'**
  String get replayGainSubtitle;

  /// Player editor and EQ: shuffleTuning
  ///
  /// In en, this message translates to:
  /// **'Shuffle tuning'**
  String get shuffleTuning;

  /// Player editor and EQ: syncThisLine
  ///
  /// In en, this message translates to:
  /// **'Sync this line'**
  String get syncThisLine;

  /// Song notes: noteFor
  ///
  /// In en, this message translates to:
  /// **'Note for {title}'**
  String noteFor(String title);

  /// Song notes: noteHint
  ///
  /// In en, this message translates to:
  /// **'Private note'**
  String get noteHint;

  /// Song notes: notesSaved
  ///
  /// In en, this message translates to:
  /// **'Note saved'**
  String get notesSaved;

  /// Song notes: songNotes
  ///
  /// In en, this message translates to:
  /// **'Song notes'**
  String get songNotes;

  /// Library and tools: addNote
  ///
  /// In en, this message translates to:
  /// **'Write note'**
  String get addNote;

  /// Library and tools: appIcon
  ///
  /// In en, this message translates to:
  /// **'App icon'**
  String get appIcon;

  /// Library and tools: iconDefault
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get iconDefault;

  /// Library and tools: iconWave
  ///
  /// In en, this message translates to:
  /// **'Wave'**
  String get iconWave;

  /// Library and tools: iconNote
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get iconNote;

  /// Library and tools: widgetInstance
  ///
  /// In en, this message translates to:
  /// **'Placed widgets'**
  String get widgetInstance;

  /// Library and tools: notificationStyle
  ///
  /// In en, this message translates to:
  /// **'Notification style'**
  String get notificationStyle;

  /// Library and tools: compact
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get compact;

  /// Library and tools: full
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get full;

  /// Library and tools: queuePresets
  ///
  /// In en, this message translates to:
  /// **'Queue presets'**
  String get queuePresets;

  /// Library and tools: saveQueuePreset
  ///
  /// In en, this message translates to:
  /// **'Save queue'**
  String get saveQueuePreset;

  /// Library and tools: loadQueuePreset
  ///
  /// In en, this message translates to:
  /// **'Load queue'**
  String get loadQueuePreset;

  /// Library and tools: presetName
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get presetName;

  /// Library and tools: batchRename
  ///
  /// In en, this message translates to:
  /// **'Batch rename'**
  String get batchRename;

  /// Library and tools: batchOrganize
  ///
  /// In en, this message translates to:
  /// **'Batch organize'**
  String get batchOrganize;

  /// Library and tools: batchOrganizeClean
  ///
  /// In en, this message translates to:
  /// **'Nothing to clean'**
  String get batchOrganizeClean;

  /// Library and tools: batchOrganizeDone
  ///
  /// In en, this message translates to:
  /// **'{n} songs organized'**
  String batchOrganizeDone(int n);

  /// Library and tools: smartCollectionHint
  ///
  /// In en, this message translates to:
  /// **'No smart collections yet'**
  String get smartCollectionHint;

  /// Library and tools: smartCollectionEmpty
  ///
  /// In en, this message translates to:
  /// **'No matching songs'**
  String get smartCollectionEmpty;

  /// Library and tools: missingFiles
  ///
  /// In en, this message translates to:
  /// **'Missing files'**
  String get missingFiles;

  /// Library and tools: relocate
  ///
  /// In en, this message translates to:
  /// **'Relocate'**
  String get relocate;

  /// Library and tools: labelColors
  ///
  /// In en, this message translates to:
  /// **'Label colors'**
  String get labelColors;

  /// Library and tools: sizeCheck
  ///
  /// In en, this message translates to:
  /// **'Compare size'**
  String get sizeCheck;

  /// Library and tools: swaraPackage
  ///
  /// In en, this message translates to:
  /// **'Swara package'**
  String get swaraPackage;

  /// Library and tools: packageCreated
  ///
  /// In en, this message translates to:
  /// **'Package created'**
  String get packageCreated;

  /// Library and tools: backupName
  ///
  /// In en, this message translates to:
  /// **'Backup name'**
  String get backupName;

  /// Library and tools: importPreview
  ///
  /// In en, this message translates to:
  /// **'Import preview'**
  String get importPreview;

  /// Library and tools: quickTileActions
  ///
  /// In en, this message translates to:
  /// **'Quick tile actions'**
  String get quickTileActions;

  /// Library and tools: noPresets
  ///
  /// In en, this message translates to:
  /// **'No presets'**
  String get noPresets;

  /// Library and tools: presetSaved
  ///
  /// In en, this message translates to:
  /// **'Preset saved'**
  String get presetSaved;

  /// Library and tools: notFound
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get notFound;

  /// Library and tools: voicePlaylist
  ///
  /// In en, this message translates to:
  /// **'play playlist '**
  String get voicePlaylist;

  /// Library and tools: voiceFolder
  ///
  /// In en, this message translates to:
  /// **'play folder '**
  String get voiceFolder;

  /// Insights and wrapped: achievements
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get achievements;

  /// Insights and wrapped: badgeFirst100
  ///
  /// In en, this message translates to:
  /// **'First 100 songs'**
  String get badgeFirst100;

  /// Insights and wrapped: badgeStreak7
  ///
  /// In en, this message translates to:
  /// **'7 day streak'**
  String get badgeStreak7;

  /// Insights and wrapped: badgeGenres5
  ///
  /// In en, this message translates to:
  /// **'5 genres explored'**
  String get badgeGenres5;

  /// Insights and wrapped: badgeGoal30
  ///
  /// In en, this message translates to:
  /// **'30 day goal'**
  String get badgeGoal30;

  /// Insights and wrapped: unlocked
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get unlocked;

  /// Insights and wrapped: locked
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get locked;

  /// Insights and wrapped: wrappedTitle
  ///
  /// In en, this message translates to:
  /// **'Swara Wrapped'**
  String get wrappedTitle;

  /// Insights and wrapped: wrappedEmpty
  ///
  /// In en, this message translates to:
  /// **'No listening history yet this year'**
  String get wrappedEmpty;

  /// Insights and wrapped: wrappedSongs
  ///
  /// In en, this message translates to:
  /// **'{n} unique songs'**
  String wrappedSongs(int n);

  /// Insights and wrapped: wrappedEntries
  ///
  /// In en, this message translates to:
  /// **'{n} listening sessions'**
  String wrappedEntries(int n);

  /// Insights and wrapped: wrappedTopSongs
  ///
  /// In en, this message translates to:
  /// **'Top songs'**
  String get wrappedTopSongs;

  /// Insights and wrapped: wrappedTopArtists
  ///
  /// In en, this message translates to:
  /// **'Top artists'**
  String get wrappedTopArtists;

  /// Insights and wrapped: wrappedTopGenres
  ///
  /// In en, this message translates to:
  /// **'Top genres'**
  String get wrappedTopGenres;

  /// Insights and wrapped: wrappedBusiestDay
  ///
  /// In en, this message translates to:
  /// **'Busiest day'**
  String get wrappedBusiestDay;

  /// Insights and wrapped: wrappedTopHour
  ///
  /// In en, this message translates to:
  /// **'Favorite hour'**
  String get wrappedTopHour;

  /// Insights and wrapped: weeklyReview
  ///
  /// In en, this message translates to:
  /// **'Weekly review'**
  String get weeklyReview;

  /// Insights and wrapped: monthlyReview
  ///
  /// In en, this message translates to:
  /// **'Monthly review'**
  String get monthlyReview;

  /// Insights and wrapped: heatmapCalendar
  ///
  /// In en, this message translates to:
  /// **'Calendar heatmap'**
  String get heatmapCalendar;

  /// Insights and wrapped: exportJson
  ///
  /// In en, this message translates to:
  /// **'Export JSON'**
  String get exportJson;

  /// Insights and wrapped: songCount
  ///
  /// In en, this message translates to:
  /// **'{n} songs'**
  String songCount(int n);

  /// Insights and wrapped: minutesLabel
  ///
  /// In en, this message translates to:
  /// **'{n} minutes'**
  String minutesLabel(int n);

  /// Backup password: backupPassword
  ///
  /// In en, this message translates to:
  /// **'Backup password'**
  String get backupPassword;

  /// Backup password: backupPasswordHint
  ///
  /// In en, this message translates to:
  /// **'Optional: encrypt the backup with a password'**
  String get backupPasswordHint;

  /// Backup password: backupPasswordEmptyWarning
  ///
  /// In en, this message translates to:
  /// **'Without a password, the backup is saved as readable plain text'**
  String get backupPasswordEmptyWarning;

  /// Backup password: backupPasswordConfirm
  ///
  /// In en, this message translates to:
  /// **'Repeat password'**
  String get backupPasswordConfirm;

  /// Backup password: backupPasswordMismatch
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get backupPasswordMismatch;

  /// Backup password: backupPasswordOptional
  ///
  /// In en, this message translates to:
  /// **'Fill only for an encrypted backup'**
  String get backupPasswordOptional;

  /// Backup password: backupPasswordRequired
  ///
  /// In en, this message translates to:
  /// **'This backup is encrypted, enter its password'**
  String get backupPasswordRequired;

  /// Backup password: backupPasswordWrong
  ///
  /// In en, this message translates to:
  /// **'Wrong password'**
  String get backupPasswordWrong;

  /// Spotify export: spotify
  ///
  /// In en, this message translates to:
  /// **'Spotify'**
  String get spotify;

  /// Spotify export: spotifyClientId
  ///
  /// In en, this message translates to:
  /// **'Spotify Client ID'**
  String get spotifyClientId;

  /// Spotify export: spotifyRedirect
  ///
  /// In en, this message translates to:
  /// **'Redirect URI'**
  String get spotifyRedirect;

  /// Spotify export: spotifyRedirectHint
  ///
  /// In en, this message translates to:
  /// **'Register the address above exactly in the Spotify Developer Dashboard, then paste your app Client ID.'**
  String get spotifyRedirectHint;

  /// Spotify export: spotifyDevHint
  ///
  /// In en, this message translates to:
  /// **'A Spotify app in development mode only serves its owner and test users, and the owner needs Spotify Premium.'**
  String get spotifyDevHint;

  /// Spotify export: spotifyLogin
  ///
  /// In en, this message translates to:
  /// **'Log in to Spotify'**
  String get spotifyLogin;

  /// Spotify export: spotifyLogout
  ///
  /// In en, this message translates to:
  /// **'Log out of Spotify'**
  String get spotifyLogout;

  /// Spotify export: spotifyLoggedIn
  ///
  /// In en, this message translates to:
  /// **'Connected to Spotify'**
  String get spotifyLoggedIn;

  /// Spotify export: spotifyNotLoggedIn
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get spotifyNotLoggedIn;

  /// Spotify export: spotifyMatch
  ///
  /// In en, this message translates to:
  /// **'Match songs'**
  String get spotifyMatch;

  /// Spotify export: spotifyMatching
  ///
  /// In en, this message translates to:
  /// **'Matching...'**
  String get spotifyMatching;

  /// Spotify export: spotifySend
  ///
  /// In en, this message translates to:
  /// **'Create Spotify playlist'**
  String get spotifySend;

  /// Spotify export: spotifySending
  ///
  /// In en, this message translates to:
  /// **'Sending...'**
  String get spotifySending;

  /// Spotify export: spotifyExportCsv
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get spotifyExportCsv;

  /// Spotify export: spotifyExportJson
  ///
  /// In en, this message translates to:
  /// **'Export JSON'**
  String get spotifyExportJson;

  /// Spotify export: spotifyPlaylistName
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get spotifyPlaylistName;

  /// Spotify export: spotifyMatchedCount
  ///
  /// In en, this message translates to:
  /// **'matched'**
  String get spotifyMatchedCount;

  /// Spotify export: spotifyPrivate
  ///
  /// In en, this message translates to:
  /// **'The playlist is created private. Only checked tracks are sent.'**
  String get spotifyPrivate;

  /// Spotify export: spotifyConfirmSend
  ///
  /// In en, this message translates to:
  /// **'Send the selected tracks to Spotify?'**
  String get spotifyConfirmSend;

  /// Spotify export: spotifyLoginFailed
  ///
  /// In en, this message translates to:
  /// **'Spotify login failed or was cancelled'**
  String get spotifyLoginFailed;

  /// Spotify export: spotifySent
  ///
  /// In en, this message translates to:
  /// **'Playlist created: {url}'**
  String spotifySent(String url);

  /// Spotify export: spotifyOpen
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get spotifyOpen;

  /// Spotify export: spotifyCopyRedirect
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get spotifyCopyRedirect;

  /// Spotify export: spotifyCopied
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get spotifyCopied;

  /// Spotify export: spotifyNoMatch
  ///
  /// In en, this message translates to:
  /// **'No matched songs'**
  String get spotifyNoMatch;

  /// Spotify export: spotifyCancel
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get spotifyCancel;

  /// Spotify export: spotifySelectSongs
  ///
  /// In en, this message translates to:
  /// **'Select songs'**
  String get spotifySelectSongs;

  /// Spotify export: spotifySaveId
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get spotifySaveId;

  /// Spotify export: spotifyExported
  ///
  /// In en, this message translates to:
  /// **'File created'**
  String get spotifyExported;

  /// Spotify export: spotifyError
  ///
  /// In en, this message translates to:
  /// **'Failed: '**
  String get spotifyError;

  /// Spotify export: spotifyProgress
  ///
  /// In en, this message translates to:
  /// **'{done} / {total}'**
  String spotifyProgress(int done, int total);

  /// Spotify export: spotifyLowConfidence
  ///
  /// In en, this message translates to:
  /// **'Weak match, not selected'**
  String get spotifyLowConfidence;

  /// Rating and labels: rate
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rate;

  /// Rating and labels: rating
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get rating;

  /// Rating and labels: clearRating
  ///
  /// In en, this message translates to:
  /// **'Clear rating'**
  String get clearRating;

  /// Rating and labels: ratePrompt
  ///
  /// In en, this message translates to:
  /// **'Rate {n} stars?'**
  String ratePrompt(int n);

  /// Rating and labels: manageLabels
  ///
  /// In en, this message translates to:
  /// **'Manage labels'**
  String get manageLabels;

  /// Rating and labels: renameLabel
  ///
  /// In en, this message translates to:
  /// **'Rename label'**
  String get renameLabel;

  /// Rating and labels: mergeLabel
  ///
  /// In en, this message translates to:
  /// **'Merge label'**
  String get mergeLabel;

  /// Rating and labels: mergeInto
  ///
  /// In en, this message translates to:
  /// **'Merge into {label}?'**
  String mergeInto(String label);

  /// Rating and labels: removeLabel
  ///
  /// In en, this message translates to:
  /// **'Remove label'**
  String get removeLabel;

  /// Rating and labels: labelName
  ///
  /// In en, this message translates to:
  /// **'Label name'**
  String get labelName;

  /// Rating and labels: noItems
  ///
  /// In en, this message translates to:
  /// **'No entries'**
  String get noItems;

  /// Library and archive: playlistFolders
  ///
  /// In en, this message translates to:
  /// **'Playlist folders'**
  String get playlistFolders;

  /// Library and archive: moveToFolder
  ///
  /// In en, this message translates to:
  /// **'Move to folder'**
  String get moveToFolder;

  /// Library and archive: newFolder
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get newFolder;

  /// Library and archive: noFolder
  ///
  /// In en, this message translates to:
  /// **'No folder'**
  String get noFolder;

  /// Library and archive: artists
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get artists;

  /// Library and archive: genres
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get genres;

  /// Library and archive: similarSongs
  ///
  /// In en, this message translates to:
  /// **'Similar songs'**
  String get similarSongs;

  /// Library and archive: listeningArchive
  ///
  /// In en, this message translates to:
  /// **'Listening archive'**
  String get listeningArchive;

  /// Library and archive: insights
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get insights;

  /// Library and archive: exportCsv
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// Library and archive: autoDj
  ///
  /// In en, this message translates to:
  /// **'Auto DJ'**
  String get autoDj;

  /// Library and archive: djPreview
  ///
  /// In en, this message translates to:
  /// **'Queue preview'**
  String get djPreview;

  /// Library and archive: djApply
  ///
  /// In en, this message translates to:
  /// **'Use this queue'**
  String get djApply;

  /// Library and archive: shuffleFair
  ///
  /// In en, this message translates to:
  /// **'Fair shuffle'**
  String get shuffleFair;

  /// Library and archive: shuffleFairHint
  ///
  /// In en, this message translates to:
  /// **'Avoid repeating an artist back to back'**
  String get shuffleFairHint;

  /// Library and archive: playModes
  ///
  /// In en, this message translates to:
  /// **'Play modes'**
  String get playModes;

  /// Library and archive: playNewest
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get playNewest;

  /// Library and archive: playLeast
  ///
  /// In en, this message translates to:
  /// **'Least played'**
  String get playLeast;

  /// Library and archive: topRated
  ///
  /// In en, this message translates to:
  /// **'Top rated'**
  String get topRated;

  /// Library and archive: playUnplayed
  ///
  /// In en, this message translates to:
  /// **'Unplayed only'**
  String get playUnplayed;

  /// Library and archive: lyricsSync
  ///
  /// In en, this message translates to:
  /// **'Sync this line'**
  String get lyricsSync;

  /// Library and archive: metadataInbox
  ///
  /// In en, this message translates to:
  /// **'Failed metadata'**
  String get metadataInbox;

  /// Library and archive: tagPreview
  ///
  /// In en, this message translates to:
  /// **'Tag change preview'**
  String get tagPreview;

  /// Library and archive: restorePreview
  ///
  /// In en, this message translates to:
  /// **'Restore preview'**
  String get restorePreview;

  /// Library and archive: incrementalBackup
  ///
  /// In en, this message translates to:
  /// **'Incremental backup'**
  String get incrementalBackup;

  /// Library and archive: freeSpace
  ///
  /// In en, this message translates to:
  /// **'Free up space'**
  String get freeSpace;

  /// Library and archive: browseRating
  ///
  /// In en, this message translates to:
  /// **'By rating'**
  String get browseRating;

  /// Library and archive: browseLabel
  ///
  /// In en, this message translates to:
  /// **'By label'**
  String get browseLabel;

  /// Library and archive: browseHistory
  ///
  /// In en, this message translates to:
  /// **'History by date'**
  String get browseHistory;

  /// Library and archive: notificationsCompact
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get notificationsCompact;

  /// Library and archive: notificationsFull
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get notificationsFull;

  /// Library and archive: songsCount
  ///
  /// In en, this message translates to:
  /// **'{n} songs'**
  String songsCount(int n);

  /// Library and archive: labelsMerged
  ///
  /// In en, this message translates to:
  /// **'{n} labels merged'**
  String labelsMerged(int n);

  /// Library and archive: ratingSet
  ///
  /// In en, this message translates to:
  /// **'{n} star rating'**
  String ratingSet(int n);

  /// Library and archive: djReady
  ///
  /// In en, this message translates to:
  /// **'{n} songs prepared'**
  String djReady(int n);

  /// Library and archive: csvSaved
  ///
  /// In en, this message translates to:
  /// **'CSV saved'**
  String get csvSaved;

  /// Library and archive: csvFailed
  ///
  /// In en, this message translates to:
  /// **'CSV export failed'**
  String get csvFailed;

  /// Library and archive: folderCreated
  ///
  /// In en, this message translates to:
  /// **'Folder created'**
  String get folderCreated;

  /// Library tools: label
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get label;

  /// Library tools: setLabel
  ///
  /// In en, this message translates to:
  /// **'Set label'**
  String get setLabel;

  /// Library tools: labelHint
  ///
  /// In en, this message translates to:
  /// **'Optional label'**
  String get labelHint;

  /// Library tools: trash
  ///
  /// In en, this message translates to:
  /// **'Recently removed'**
  String get trash;

  /// Library tools: trashEmpty
  ///
  /// In en, this message translates to:
  /// **'Nothing in trash'**
  String get trashEmpty;

  /// Library tools: restore
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// Library tools: removeForever
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get removeForever;

  /// Library tools: clearTrash
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get clearTrash;

  /// Library tools: verifyBackup
  ///
  /// In en, this message translates to:
  /// **'Verify backup'**
  String get verifyBackup;

  /// Library tools: storageReport
  ///
  /// In en, this message translates to:
  /// **'Storage breakdown'**
  String get storageReport;

  /// Library tools: searchHistory
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchHistory;

  /// Library tools: advancedFilters
  ///
  /// In en, this message translates to:
  /// **'Advanced filters'**
  String get advancedFilters;

  /// Library tools: goal
  ///
  /// In en, this message translates to:
  /// **'Daily listening goal'**
  String get goal;

  /// Library tools: goalMinutes
  ///
  /// In en, this message translates to:
  /// **'Target minutes'**
  String get goalMinutes;

  /// Library tools: reports
  ///
  /// In en, this message translates to:
  /// **'Listening report'**
  String get reports;

  /// Library tools: heatmap
  ///
  /// In en, this message translates to:
  /// **'Listening heatmap'**
  String get heatmap;

  /// Library tools: diagnostics
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// Library tools: diagnosticsEmpty
  ///
  /// In en, this message translates to:
  /// **'No issues recorded'**
  String get diagnosticsEmpty;

  /// Library tools: shareLog
  ///
  /// In en, this message translates to:
  /// **'Share log'**
  String get shareLog;

  /// Library tools: exportM3u
  ///
  /// In en, this message translates to:
  /// **'Export M3U'**
  String get exportM3u;

  /// Library tools: relativePaths
  ///
  /// In en, this message translates to:
  /// **'Relative paths'**
  String get relativePaths;

  /// Library tools: customCover
  ///
  /// In en, this message translates to:
  /// **'Set custom cover'**
  String get customCover;

  /// Library tools: widgetSettings
  ///
  /// In en, this message translates to:
  /// **'Widget layout'**
  String get widgetSettings;

  /// Library tools: queueRows
  ///
  /// In en, this message translates to:
  /// **'Up-next rows'**
  String get queueRows;

  /// Library tools: compactWidget
  ///
  /// In en, this message translates to:
  /// **'Compact style'**
  String get compactWidget;

  /// Library tools: speed
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get speed;

  /// Library tools: sessionHistory
  ///
  /// In en, this message translates to:
  /// **'Played this session'**
  String get sessionHistory;

  /// Library tools: lrcTimeline
  ///
  /// In en, this message translates to:
  /// **'Timed lyrics editor'**
  String get lrcTimeline;

  /// Library tools: parseFilename
  ///
  /// In en, this message translates to:
  /// **'Parse filename to tags'**
  String get parseFilename;

  /// Library tools: autoCollections
  ///
  /// In en, this message translates to:
  /// **'Smart collections'**
  String get autoCollections;

  /// Library tools: volumeFilter
  ///
  /// In en, this message translates to:
  /// **'Storage volume'**
  String get volumeFilter;

  /// Library tools: autoBrowseMore
  ///
  /// In en, this message translates to:
  /// **'More browse categories'**
  String get autoBrowseMore;

  /// Library tools: labelApplied
  ///
  /// In en, this message translates to:
  /// **'Label applied to {count} songs'**
  String labelApplied(int count);

  /// Library tools: goalSaved
  ///
  /// In en, this message translates to:
  /// **'Goal saved'**
  String get goalSaved;

  /// Library tools: noGoal
  ///
  /// In en, this message translates to:
  /// **'No goal set'**
  String get noGoal;

  /// Library tools: parsedPreview
  ///
  /// In en, this message translates to:
  /// **'Preview: {artist} - {title}'**
  String parsedPreview(String artist, String title);

  /// Library tools: applyParsed
  ///
  /// In en, this message translates to:
  /// **'Apply parsed tags'**
  String get applyParsed;

  /// Library tools: m3uSaved
  ///
  /// In en, this message translates to:
  /// **'M3U saved'**
  String get m3uSaved;

  /// Library tools: restartForWidget
  ///
  /// In en, this message translates to:
  /// **'Restart the app to apply widget layout'**
  String get restartForWidget;

  /// Library tools: trashConfirm
  ///
  /// In en, this message translates to:
  /// **'Move \"{name}\" to trash? It can be restored later.'**
  String trashConfirm(String name);

  /// Library tools: restoreConfirm
  ///
  /// In en, this message translates to:
  /// **'Restore \"{name}\" to the library?'**
  String restoreConfirm(String name);

  /// Library tools: permanentConfirm
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\" from trash permanently? This cannot be undone.'**
  String permanentConfirm(String name);

  /// Library tools: clearTrashConfirm
  ///
  /// In en, this message translates to:
  /// **'Empty the trash? All entries will be removed permanently.'**
  String get clearTrashConfirm;

  /// Library tools: verifyResult
  ///
  /// In en, this message translates to:
  /// **'Found in backup: {songs} songs, {playlists} playlists, {lyrics} lyrics'**
  String verifyResult(int songs, int playlists, int lyrics);

  /// Library tools: minutesToday
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes today'**
  String minutesToday(int minutes);

  /// Library tools: clearHistory
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get clearHistory;

  /// Library tools: moreTools
  ///
  /// In en, this message translates to:
  /// **'More tools'**
  String get moreTools;

  /// Library tools: share
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// Library tools: all
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// Library tools: newSongs
  ///
  /// In en, this message translates to:
  /// **'New songs'**
  String get newSongs;

  /// Library tools: unplayed
  ///
  /// In en, this message translates to:
  /// **'Unplayed'**
  String get unplayed;

  /// Library tools: markPlayed
  ///
  /// In en, this message translates to:
  /// **'Mark played'**
  String get markPlayed;

  /// Library tools: coverSaved
  ///
  /// In en, this message translates to:
  /// **'Cover saved'**
  String get coverSaved;

  /// Library tools: more
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// Library tools: internalStorage
  ///
  /// In en, this message translates to:
  /// **'Internal'**
  String get internalStorage;

  /// Library tools: sdCard
  ///
  /// In en, this message translates to:
  /// **'SD card'**
  String get sdCard;

  /// Library tools: backupTooNew
  ///
  /// In en, this message translates to:
  /// **'Backup from a newer version is not supported'**
  String get backupTooNew;

  /// Library tools: sessionHistoryEmpty
  ///
  /// In en, this message translates to:
  /// **'No songs played this session'**
  String get sessionHistoryEmpty;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'id'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'id':
      return AppLocalizationsId();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
