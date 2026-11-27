import 'package:flutter/foundation.dart';
import '../core/api/epidemic_sound_api.dart';
import '../core/api/jamendo_api.dart';
import '../core/api/spotify_api.dart';
import '../core/constants/api_constants.dart';
import '../models/track_model.dart';
import '../models/album_model.dart';
import '../models/artist_model.dart';

class MusicProvider extends ChangeNotifier {
  static const int _batchSize = 100;

  final SpotifyApi _spotifyApi = SpotifyApi();
  final EpidemicSoundApi _epidemicApi = EpidemicSoundApi();
  final JamendoApi _jamendoApi = JamendoApi();

  // State Variables
  List<TrackModel> _trendingTracks = [];
  List<TrackModel> _upcomingTracks = [];
  List<TrackModel> _royaltyFreeTracks = [];
  List<TrackModel> _genreTracks = [];
  List<AlbumModel> _featuredAlbums = [];
  List<ArtistModel> _popularArtists = [];
  List<TrackModel> _searchResults = [];

  int _trendingOffset = 0;
  int _upcomingOffset = 0;
  int _royaltyFreeOffset = 0;
  int _genreOffset = 0;
  int _albumsOffset = 0;
  int _artistsOffset = 0;
  int _searchOffset = 0;

  bool _hasMoreTrending = true;
  bool _hasMoreUpcoming = true;
  bool _hasMoreRoyaltyFree = true;
  bool _hasMoreGenre = true;
  bool _hasMoreAlbums = true;
  bool _hasMoreArtists = true;
  bool _hasMoreSearch = true;

  String _selectedGenre = 'All';
  LanguageOption _selectedLanguage = ApiConstants.languages.first; // Default: All Languages

  bool _isLoadingTrending = false;
  bool _isLoadingUpcoming = false;
  bool _isLoadingRoyaltyFree = false;
  bool _isLoadingGenre = false;
  bool _isLoadingAlbums = false;
  bool _isLoadingArtists = false;
  bool _isSearching = false;
  String _lastSearchQuery = '';

  // Getters
  List<TrackModel> get trendingTracks => _trendingTracks;
  List<TrackModel> get upcomingTracks => _upcomingTracks;
  List<TrackModel> get royaltyFreeTracks => _royaltyFreeTracks;
  List<TrackModel> get genreTracks => _genreTracks;
  List<AlbumModel> get featuredAlbums => _featuredAlbums;
  List<ArtistModel> get popularArtists => _popularArtists;
  List<TrackModel> get searchResults => _searchResults;

  String get selectedGenre => _selectedGenre;
  LanguageOption get selectedLanguage => _selectedLanguage;
  bool get isLoadingTrending => _isLoadingTrending;
  bool get isLoadingUpcoming => _isLoadingUpcoming;
  bool get isLoadingRoyaltyFree => _isLoadingRoyaltyFree;
  bool get isLoadingGenre => _isLoadingGenre;
  bool get isLoadingAlbums => _isLoadingAlbums;
  bool get isLoadingArtists => _isLoadingArtists;
  bool get isSearching => _isSearching;
  String get lastSearchQuery => _lastSearchQuery;

  bool get hasMoreTrending => _hasMoreTrending;
  bool get hasMoreUpcoming => _hasMoreUpcoming;
  bool get hasMoreRoyaltyFree => _hasMoreRoyaltyFree;
  bool get hasMoreGenre => _hasMoreGenre;
  bool get hasMoreAlbums => _hasMoreAlbums;
  bool get hasMoreArtists => _hasMoreArtists;
  bool get hasMoreSearch => _hasMoreSearch;

  MusicProvider() {
    loadHomeData();
  }

  /// Append unique items to target list and return count of newly added items
  int _appendUnique<T>(List<T> target, List<T> incoming, String Function(T) getId) {
    final existingIds = target.map(getId).toSet();
    int added = 0;
    for (final item in incoming) {
      if (existingIds.add(getId(item))) {
        target.add(item);
        added++;
      }
    }
    return added;
  }

  /// Initial load for home screen with unlimited catalog sections
  Future<void> loadHomeData() async {
    fetchTrendingTracks();
    fetchUpcomingTracks();
    fetchRoyaltyFreeTracks();
    fetchFeaturedAlbums();
    fetchPopularArtists();
    fetchGenreTracks(_selectedGenre);
  }

  /// Update selected language and refresh data
  Future<void> setLanguage(LanguageOption language) async {
    if (_selectedLanguage.code == language.code && _selectedLanguage.searchTag == language.searchTag) return;
    _selectedLanguage = language;
    notifyListeners();

    debugPrint('🌐 [MusicProvider] Language switched to: ${language.name} (${language.code})');
    await Future.wait([
      fetchTrendingTracks(),
      fetchUpcomingTracks(),
      fetchRoyaltyFreeTracks(),
      fetchGenreTracks(_selectedGenre),
      if (_lastSearchQuery.isNotEmpty) search(_lastSearchQuery),
    ]);
  }

  /// Fetch Upcoming & New Releases (Unlimited pagination)
  Future<void> fetchUpcomingTracks({bool loadMore = false}) async {
    if (_isLoadingUpcoming) return;
    if (loadMore && !_hasMoreUpcoming) return;
    _isLoadingUpcoming = true;
    notifyListeners();

    try {
      if (!loadMore) {
        _upcomingOffset = 0;
        _hasMoreUpcoming = true;
      }

      final query = (_selectedLanguage.searchTag != null && _selectedLanguage.searchTag!.isNotEmpty)
          ? 'new releases ${_selectedLanguage.searchTag}'
          : 'upcoming new releases 2026';

      var tracks = await _spotifyApi.searchTracks(
        query: query,
        limit: _batchSize,
        offset: _upcomingOffset,
        language: _selectedLanguage,
      );

      if (tracks.isEmpty) {
        tracks = await _jamendoApi.getTrendingTracks(
          limit: _batchSize,
          offset: _upcomingOffset,
          boost: 'buzz_rate',
          language: _selectedLanguage,
        );
      }

      if (loadMore) {
        final added = _appendUnique(_upcomingTracks, tracks, (t) => t.id);
        _upcomingOffset += _batchSize;
        if (tracks.isEmpty || added == 0) _hasMoreUpcoming = false;
      } else {
        _upcomingTracks = tracks;
        _upcomingOffset = _batchSize;
        _hasMoreUpcoming = tracks.isNotEmpty;
      }
    } catch (e) {
      debugPrint('Error fetchUpcomingTracks: $e');
    } finally {
      _isLoadingUpcoming = false;
      notifyListeners();
    }
  }

  /// Fetch Epidemic Sound Royalty-Free Creator Tracks (Unlimited pagination)
  Future<void> fetchRoyaltyFreeTracks({bool loadMore = false}) async {
    if (_isLoadingRoyaltyFree) return;
    if (loadMore && !_hasMoreRoyaltyFree) return;
    _isLoadingRoyaltyFree = true;
    notifyListeners();

    try {
      if (!loadMore) {
        _royaltyFreeOffset = 0;
        _hasMoreRoyaltyFree = true;
      }

      final tracks = await _epidemicApi.getTrendingTracks(limit: _batchSize, offset: _royaltyFreeOffset);
      if (loadMore) {
        final added = _appendUnique(_royaltyFreeTracks, tracks, (t) => t.id);
        _royaltyFreeOffset += _batchSize;
        if (tracks.isEmpty || added == 0) _hasMoreRoyaltyFree = false;
      } else {
        _royaltyFreeTracks = tracks;
        _royaltyFreeOffset = _batchSize;
        _hasMoreRoyaltyFree = tracks.isNotEmpty;
      }
    } catch (e) {
      debugPrint('Error fetchRoyaltyFreeTracks: $e');
    } finally {
      _isLoadingRoyaltyFree = false;
      notifyListeners();
    }
  }

  /// Fetch trending tracks (Unlimited pagination)
  Future<void> fetchTrendingTracks({bool loadMore = false}) async {
    if (_isLoadingTrending) return;
    if (loadMore && !_hasMoreTrending) return;
    _isLoadingTrending = true;
    notifyListeners();

    try {
      if (!loadMore) {
        _trendingOffset = 0;
        _hasMoreTrending = true;
      }

      final tracks = await _spotifyApi.getTopTracks(
        limit: _batchSize,
        offset: _trendingOffset,
        language: _selectedLanguage,
      );
      if (loadMore) {
        final added = _appendUnique(_trendingTracks, tracks, (t) => t.id);
        _trendingOffset += _batchSize;
        if (tracks.isEmpty || added == 0) _hasMoreTrending = false;
      } else {
        _trendingTracks = tracks;
        _trendingOffset = _batchSize;
        _hasMoreTrending = tracks.isNotEmpty;
      }
    } catch (e) {
      debugPrint('Error fetchTrendingTracks: $e');
    } finally {
      _isLoadingTrending = false;
      notifyListeners();
    }
  }

  /// Fetch tracks by selected Genre dynamically from API (Unlimited pagination)
  Future<void> setGenre(String genre) async {
    if (_selectedGenre == genre && _genreTracks.isNotEmpty && !_isLoadingGenre) return;
    _selectedGenre = genre;
    _genreTracks = [];
    _genreOffset = 0;
    _hasMoreGenre = true;
    _isLoadingGenre = true;
    notifyListeners();

    debugPrint('🎧 [MusicProvider] Genre filter activated: $genre (API fetching...)');
    await fetchGenreTracks(genre);
  }

  Future<void> fetchGenreTracks(String genre, {bool loadMore = false}) async {
    if (loadMore && (_isLoadingGenre || !_hasMoreGenre)) return;
    _isLoadingGenre = true;
    notifyListeners();

    try {
      if (!loadMore) {
        _genreOffset = 0;
        _hasMoreGenre = true;
      }

      final tracks = await _spotifyApi.getTracksByGenre(
        genre: genre,
        limit: _batchSize,
        offset: _genreOffset,
        language: _selectedLanguage,
      );
      if (loadMore) {
        final added = _appendUnique(_genreTracks, tracks, (t) => t.id);
        _genreOffset += _batchSize;
        if (tracks.isEmpty || added == 0) _hasMoreGenre = false;
      } else {
        _genreTracks = tracks;
        _genreOffset = _batchSize;
        _hasMoreGenre = tracks.isNotEmpty;
      }
      debugPrint('✅ [MusicProvider] Loaded ${_genreTracks.length} tracks for genre: "$genre" from API');
    } catch (e) {
      debugPrint('❌ Error fetchGenreTracks: $e');
    } finally {
      _isLoadingGenre = false;
      notifyListeners();
    }
  }

  /// Fetch Featured Albums (Unlimited pagination)
  Future<void> fetchFeaturedAlbums({bool loadMore = false}) async {
    if (_isLoadingAlbums) return;
    if (loadMore && !_hasMoreAlbums) return;
    _isLoadingAlbums = true;
    notifyListeners();

    try {
      if (!loadMore) {
        _albumsOffset = 0;
        _hasMoreAlbums = true;
      }

      final albums = await _spotifyApi.getFeaturedAlbums(limit: _batchSize, offset: _albumsOffset);
      if (loadMore) {
        final added = _appendUnique(_featuredAlbums, albums, (a) => a.id);
        _albumsOffset += _batchSize;
        if (albums.isEmpty || added == 0) _hasMoreAlbums = false;
      } else {
        _featuredAlbums = albums;
        _albumsOffset = _batchSize;
        _hasMoreAlbums = albums.isNotEmpty;
      }
    } catch (e) {
      debugPrint('Error fetchFeaturedAlbums: $e');
    } finally {
      _isLoadingAlbums = false;
      notifyListeners();
    }
  }

  /// Fetch Popular Artists (Unlimited pagination)
  Future<void> fetchPopularArtists({bool loadMore = false}) async {
    if (_isLoadingArtists) return;
    if (loadMore && !_hasMoreArtists) return;
    _isLoadingArtists = true;
    notifyListeners();

    try {
      if (!loadMore) {
        _artistsOffset = 0;
        _hasMoreArtists = true;
      }

      final artists = await _spotifyApi.getPopularArtists(limit: _batchSize, offset: _artistsOffset);
      if (loadMore) {
        final added = _appendUnique(_popularArtists, artists, (a) => a.id);
        _artistsOffset += _batchSize;
        if (artists.isEmpty || added == 0) _hasMoreArtists = false;
      } else {
        _popularArtists = artists;
        _artistsOffset = _batchSize;
        _hasMoreArtists = artists.isNotEmpty;
      }
    } catch (e) {
      debugPrint('Error fetchPopularArtists: $e');
    } finally {
      _isLoadingArtists = false;
      notifyListeners();
    }
  }

  /// Search Tracks across all music sources (Unlimited pagination)
  Future<void> search(String query, {bool loadMore = false}) async {
    if (loadMore && (_isSearching || !_hasMoreSearch)) return;

    if (!loadMore) {
      _lastSearchQuery = query;
      _searchOffset = 0;
      _hasMoreSearch = true;
      if (query.trim().isEmpty) {
        _searchResults = [];
        _isSearching = false;
        notifyListeners();
        return;
      }
    }

    _isSearching = true;
    notifyListeners();

    try {
      final tracks = await _spotifyApi.searchTracks(
        query: query,
        limit: _batchSize,
        offset: _searchOffset,
        language: _selectedLanguage,
      );
      if (loadMore) {
        final added = _appendUnique(_searchResults, tracks, (t) => t.id);
        _searchOffset += _batchSize;
        if (tracks.isEmpty || added == 0) _hasMoreSearch = false;
      } else {
        _searchResults = tracks;
        _searchOffset = _batchSize;
        _hasMoreSearch = tracks.isNotEmpty;
      }
    } catch (e) {
      debugPrint('Error search: $e');
      if (!loadMore) _searchResults = [];
    } finally {
      _isSearching = false;
      notifyListeners();
    }
  }

  /// Clear search results
  void clearSearch() {
    _searchResults = [];
    _lastSearchQuery = '';
    _searchOffset = 0;
    _hasMoreSearch = true;
    _isSearching = false;
    notifyListeners();
  }

  /// Get tracks for a specific album (Supports unlimited pagination)
  Future<List<TrackModel>> getAlbumTracks(AlbumModel album, {int limit = 100, int offset = 0}) async {
    try {
      return await _spotifyApi.searchTracks(query: 'album:"${album.name}"', limit: limit, offset: offset);
    } catch (e) {
      debugPrint('Error getAlbumTracks: $e');
      return [];
    }
  }

  /// Get tracks for a specific artist (Supports unlimited pagination)
  Future<List<TrackModel>> getArtistTracks(ArtistModel artist, {int limit = 100, int offset = 0}) async {
    try {
      return await _spotifyApi.searchTracks(query: 'artist:"${artist.name}"', limit: limit, offset: offset);
    } catch (e) {
      debugPrint('Error getArtistTracks: $e');
      return [];
    }
  }

  /// Fetch extended catalog of albums for See All view (Unlimited)
  Future<List<AlbumModel>> fetchAllAlbums({int limit = 100, int offset = 0}) async {
    try {
      final albums = await _spotifyApi.getFeaturedAlbums(limit: limit, offset: offset);
      return albums;
    } catch (e) {
      debugPrint('Error fetchAllAlbums: $e');
      return offset == 0 ? _featuredAlbums : [];
    }
  }

  /// Fetch extended catalog of artists for See All view (Unlimited)
  Future<List<ArtistModel>> fetchAllArtists({int limit = 100, int offset = 0}) async {
    try {
      final artists = await _spotifyApi.getPopularArtists(limit: limit, offset: offset);
      return artists;
    } catch (e) {
      debugPrint('Error fetchAllArtists: $e');
      return offset == 0 ? _popularArtists : [];
    }
  }
}
