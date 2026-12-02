import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/session/session_guard.dart';
import '../models/edit_profile_view_model.dart';
import '../models/favorites_view_model.dart';
import '../screens/about_screen.dart';
import '../screens/edit_profile_screen.dart';
import '../screens/favorites_screen.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/main_screen.dart';
import '../screens/movie_detail_loader.dart';
import '../screens/movie_list_screen.dart';
import '../screens/movie_search_screen.dart';
import '../screens/my_ratings_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/register_screen.dart';
import '../screens/signup_screen.dart';
import '../screens/splash_screen.dart';
import '../models/tmdb_movie_dto.dart';
import '../services/app_info_service.dart';
import '../services/favorite_api_service.dart';
import '../services/rating_api_service.dart';
import '../services/tmdb_movie_service.dart';
import '../view_models/movie_home_view_model.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/learning_member_session.dart';
import '../view_models/paged_movies_view_model.dart';
import '../view_models/my_ratings_view_model.dart';
import '../services/member_api_service.dart';
import '../view_models/about_view_model.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/movielog_button.dart';
import 'auth_redirect.dart';

class AppRouter {
  AppRouter._();

  // 하단 탭과 1:1로 대응하는 경로들. 현재 위치가 이 중 어디에 속하는지로
  // NavigationBar의 selectedIndex를 계산한다.
  static const _tabPaths = ['/home', '/movies', '/my'];

  // root Navigator를 가리키는 키. 하단 NavigationBar를 가리는 화면에서 쓴다.
  static final rootNavigatorKey = GlobalKey<NavigatorState>();

  static GoRouter createRouter(AuthViewModel authViewModel) {
    return GoRouter(
      initialLocation: '/start',
      navigatorKey: rootNavigatorKey, // GoRouter 전체가 쓸 root Navigator
      refreshListenable: authViewModel, // 인증 상태가 바뀌면 redirect를 다시 실행합니다.
      redirect: (context, state) =>
          authRedirect(authViewModel.status, state.uri.path),
      routes: [
        GoRoute(
          path: '/start', // 스플래시: 토큰 확인 중 / 확인 실패 시 재시도
          builder: (context, state) {
            final auth = context.watch<AuthViewModel>();
            return SplashScreen(
              message: auth.message,
              onRetry: auth.status == AuthStatus.retryRequired
                  ? auth.restoreSession
                  : null,
            );
          },
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/signup',
          builder: (context, state) => const SignupScreen(),
        ),
        ShellRoute(
          builder: (context, state, child) {
            final index = _tabPaths.indexWhere(
              (path) => state.uri.toString().startsWith(path),
            );
            return MainScreen(
              currentIndex: index == -1 ? 0 : index,
              child: child,
            );
          },
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) =>
                  ChangeNotifierProvider<MovieHomeViewModel>(
                    create: (context) =>
                        MovieHomeViewModel(context.read<TmdbMovieService>())
                          ..loadPopular(),
                    child: const HomeScreen(),
                  ),
            ),
            GoRoute(
              path: '/movies',
              builder: (context, state) =>
                  ChangeNotifierProvider<PagedMoviesViewModel>(
                    create: (context) => PagedMoviesViewModel(
                      tmdbApi: context.read<TmdbMovieService>(),
                    )..loadInitial(),
                    child: const MovieListScreen(),
                  ),
              routes: [
                // ':movieId'보다 앞에 둬야 /movies/search가 영화 ID로 해석되지 않는다.
                GoRoute(
                  path: 'search', // 최종 경로: /movies/search
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) => ChangeNotifierProvider(
                    create: (_) => PagedMoviesViewModel(
                      tmdbApi: context.read<TmdbMovieService>(),
                    ),
                    child: MovieSearchScreen(
                      onOpenMovie: (movie) async {
                        await context.push('/movies/${movie.id}', extra: movie);
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: ':movieId', // 최종 경로: /movies/{TMDB id}
                  // root Navigator 위에 표시해 하단 NavigationBar를 가린다.
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) {
                    final id = int.tryParse(
                      state.pathParameters['movieId'] ?? '',
                    );
                    if (id == null || id < 1) {
                      return const Scaffold(
                        body: Center(child: Text('영화 ID가 올바르지 않습니다.')),
                      );
                    }
                    final extra = state.extra;
                    final member = context.watch<AuthViewModel>().member;
                    final guard = context.read<SessionGuard>();

                    // 내 정보가 준비되고 현재 세션과 일치할 때까지 로딩을 보여 줍니다.
                    if (member == null || guard.accountId != member.email) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }

                    return ChangeNotifierProvider<FavoriteDetailViewModel>(
                      // 계정이나 세션이 바뀌면 새 ViewModel을 만든다.
                      key: ValueKey('${member.email}:${guard.generation}'),
                      create: (_) => FavoriteDetailViewModel(
                        movieId: id,
                        favoriteApi: context.read<FavoriteApiService>(),
                        sessionGuard: guard,
                        accountId: member.email,
                        onSessionExpired: context
                            .read<AuthViewModel>()
                            .expireSession,
                      ),
                      child: MovieDetailLoader(
                        movieId: id,
                        initialMovie: extra is TmdbMovieDto && extra.id == id
                            ? extra
                            : null,
                      ),
                    );
                  },
                ),
              ],
            ),
            GoRoute(
              path: '/my',
              builder: (context, state) => const ProfileScreen(),
              routes: [
                GoRoute(
                  path: 'about', // 최종 경로: /my/about (AboutScreen.routePath)
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) =>
                      ChangeNotifierProvider<AboutViewModel>(
                        create: (context) =>
                            AboutViewModel(context.read<AppInfoService>())
                              ..load(),
                        child: const AboutScreen(),
                      ),
                ),
                GoRoute(
                  path: 'profile/edit', // 최종 경로: /my/profile/edit
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) {
                    final auth = context.watch<AuthViewModel>();
                    if (auth.member == null) {
                      return Scaffold(
                        appBar: AppBar(
                          centerTitle: true,
                          title: const Text('프로필 수정'),
                        ),
                        body: Center(
                          child: auth.memberStatus == MemberLoadStatus.error
                              ? MovieLogButton(
                                  label: '다시 시도',
                                  onPressed: () => auth.loadMember(force: true),
                                )
                              : const CircularProgressIndicator(),
                        ),
                      );
                    }
                    return ChangeNotifierProvider<EditProfileViewModel>(
                      create: (context) => EditProfileViewModel(
                        context.read<MemberApiService>(),
                        auth,
                      ),
                      child: const EditProfileScreen(),
                    );
                  },
                ),
                GoRoute(
                  path: 'favorites', // 최종 경로: /my/favorites
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) {
                    final auth = context.watch<AuthViewModel>();
                    final member = auth.member;
                    final guard = context.read<SessionGuard>();
                    if (member == null) {
                      return Scaffold(
                        appBar: AppBar(
                          title: const Text('내 즐겨찾기'),
                          centerTitle: true,
                        ),
                        body: Center(
                          child: auth.memberStatus == MemberLoadStatus.error
                              ? FilledButton(
                                  onPressed: auth.loadMember,
                                  child: const Text('내 정보 다시 조회'),
                                )
                              : const CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (guard.accountId != member.email) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return ChangeNotifierProvider(
                      // 계정이나 세션이 바뀌면 새 ViewModel을 만든다.
                      key: ValueKey('${member.email}:${guard.generation}'),
                      create: (_) => FavoritesViewModel(
                        favoriteApi: context.read<FavoriteApiService>(),
                        tmdbApi: context.read<TmdbMovieService>(),
                        sessionGuard: guard,
                        accountId: member.email,
                        onSessionExpired: context
                            .read<AuthViewModel>()
                            .expireSession,
                      ),
                      child: FavoritesScreen(
                        onOpenMovie: (movie) async {
                          await context.push(
                            '/movies/${movie.id}',
                            extra: movie,
                          );
                        },
                      ),
                    );
                  },
                ),
                GoRoute(
                  path: 'ratings', // 최종 경로: /my/ratings
                  // root Navigator 위에 표시해 하단 NavigationBar를 가린다.
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (context, state) {
                    // 회원가입에 성공하면 세션에 저장된 학습용 회원 ID를 쓴다.
                    final id = context.read<LearningMemberSession>().memberId;
                    if (id == null) {
                      return Scaffold(
                        appBar: AppBar(
                          centerTitle: true,
                          title: const Text('내가 등록한 평점'),
                        ),
                        body: const Center(child: Text('학습용 회원가입이 필요합니다.')),
                      );
                    }
                    return ChangeNotifierProvider<MyRatingsViewModel>(
                      create: (context) => MyRatingsViewModel(
                        context.read<RatingApiService>(),
                        context.read<TmdbMovieService>(),
                        id,
                        context.read<AuthViewModel>(),
                      )..load(),
                      child: const MyRatingsScreen(),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
