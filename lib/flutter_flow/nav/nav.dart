import '/ads/croix_ad_stub.dart'
    if (dart.library.js_interop) '/ads/croix_ad_web.dart';
import '/payments/payment_requests_widget.dart';
import '/croix/croix_history_widget.dart';
import '/services/poster_tracking.dart';
import '/community/community_story_link.dart';
import '/community/community_story_viewer.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:page_transition/page_transition.dart';
import 'package:provider/provider.dart';
import '/backend/backend.dart';
import '/backend/schema/structs/index.dart';
import '/backend/schema/enums/enums.dart';

import '/auth/base_auth_user_provider.dart';

import '/services/startup_images.dart';
import '/main.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/lat_lng.dart';
import '/flutter_flow/place.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'serialization_util.dart';

import '/index.dart';

export 'package:go_router/go_router.dart';
export 'serialization_util.dart';

const kTransitionInfoKey = '__transition_info__';

GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class AppStateNotifier extends ChangeNotifier {
  AppStateNotifier._();

  static AppStateNotifier? _instance;
  static AppStateNotifier get instance => _instance ??= AppStateNotifier._();

  @visibleForTesting
  static AppStateNotifier createForTesting() => AppStateNotifier._();

  BaseAuthUser? initialUser;
  BaseAuthUser? user;
  bool showSplashImage = true;
  String? _redirectLocation;

  /// Determines whether the app will refresh and build again when a sign
  /// in or sign out happens. This is useful when the app is launched or
  /// on an unexpected logout. However, this must be turned off when we
  /// intend to sign in/out and then navigate or perform any actions after.
  /// Otherwise, this will trigger a refresh and interrupt the action(s).
  bool notifyOnAuthChange = true;

  bool get loading => user == null || showSplashImage;
  bool get loggedIn =>
      (user?.loggedIn ?? false) && !(user?.isAnonymous ?? false);
  bool get initiallyLoggedIn =>
      (initialUser?.loggedIn ?? false) && !(initialUser?.isAnonymous ?? false);
  bool get shouldRedirect => loggedIn && _redirectLocation != null;

  String getRedirectLocation() => _redirectLocation!;
  bool hasRedirect() => _redirectLocation != null;
  void setRedirectLocationIfUnset(String loc) => _redirectLocation ??= loc;
  void clearRedirectLocation() => _redirectLocation = null;

  /// Mark as not needing to notify on a sign in / out when we intend
  /// to perform subsequent actions (such as navigation) afterwards.
  void updateNotifyOnAuthChange(bool notify) => notifyOnAuthChange = notify;

  void update(BaseAuthUser newUser) {
    final shouldRevealInitialRoute = showSplashImage;
    final shouldUpdate =
        user?.uid == null || newUser.uid == null || user?.uid != newUser.uid;
    initialUser ??= newUser;
    user = newUser;
    // The auth stream has now resolved the restored session. Keeping the
    // splash visible for a fixed duration only delays returning users.
    showSplashImage = false;
    // Refresh the app on auth change unless explicitly marked otherwise.
    // No need to update unless the user has changed.
    if (shouldRevealInitialRoute || (notifyOnAuthChange && shouldUpdate)) {
      notifyListeners();
    }
    // Once again mark the notifier as needing to update on auth change
    // (in order to catch sign in / out events).
    updateNotifyOnAuthChange(true);
  }

  void stopShowingSplashImage() {
    if (!showSplashImage) {
      return;
    }
    showSplashImage = false;
    notifyListeners();
  }
}

GoRouter createRouter(AppStateNotifier appStateNotifier) => GoRouter(
      initialLocation: '/',
      debugLogDiagnostics: true,
      refreshListenable: appStateNotifier,
      navigatorKey: appNavigatorKey,
      errorBuilder: (context, state) =>
          appStateNotifier.loggedIn ? NavBarPage() : AuthentificationWidget(),
      routes: [
        FFRoute(
          name: '_initialize',
          path: '/',
          builder: (context, _) => appStateNotifier.loggedIn
              ? NavBarPage()
              : AuthentificationWidget(),
        ),
        FFRoute(
          name: TiragesWidget.routeName,
          path: TiragesWidget.routePath,
          builder: (context, params) {
            final id =
                sharedDocumentId(params.state.uri.queryParameters['drawId']);
            if (id != null) {
              return NavBarPage(
                  key: ValueKey(('draw', id)),
                  initialPage: 'Tirages',
                  page: TiragesWidget(drawId: id));
            }
            return params.isEmpty
                ? NavBarPage(initialPage: 'Tirages')
                : TiragesWidget();
          },
        ),
        FFRoute(
          name: TchalaWidget.routeName,
          path: TchalaWidget.routePath,
          builder: (context, params) => params.isEmpty
              ? NavBarPage(initialPage: 'Tchala')
              : TchalaWidget(),
        ),
        FFRoute(
          name: TchalaWidget.saintsRouteName,
          path: '${TchalaWidget.routePath}/saints',
          builder: (context, _) => NavBarPage(
            initialPage: 'Tchala',
            page: const TchalaWidget(openSaints: true),
          ),
        ),
        FFRoute(
          name: ParametresWidget.routeName,
          path: ParametresWidget.routePath,
          builder: (context, params) => ParametresWidget(),
        ),
        FFRoute(
          name: StripeWidget.routeName,
          path: StripeWidget.routePath,
          builder: (context, params) => StripeWidget(),
        ),
        FFRoute(
          name: AuthentificationWidget.routeName,
          path: AuthentificationWidget.routePath,
          builder: (context, params) => AuthentificationWidget(),
        ),
        FFRoute(
          name: RegistrationCompletionWidget.routeName,
          path: RegistrationCompletionWidget.routePath,
          requireAuth: true,
          builder: (context, params) => const RegistrationCompletionWidget(),
        ),
        FFRoute(
          name: CroixWidget.routeName,
          path: CroixWidget.routePath,
          builder: (context, params) => gateCroix(CroixWidget(
              croixId: sharedDocumentId(
                  params.state.uri.queryParameters['croixId']))),
        ),
        FFRoute(
          name: CroixHistoryWidget.routeName,
          path: CroixHistoryWidget.routePath,
          builder: (context, params) => const CroixHistoryWidget(),
        ),
        FFRoute(
          name: communityStoryRouteName,
          path: communityStoryPath,
          builder: (context, params) {
            final storyId = params.state.uri.queryParameters['story'];
            return CommunityStoryViewer(
              key: ValueKey(storyId),
              initialStoryId: storyId,
              shareUri: communityStoryShareUri,
              onClose: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.goNamed(HomeWidget.routeName);
                }
              },
            );
          },
        ),
        FFRoute(
          name: YoutubeWidget.routeName,
          path: YoutubeWidget.routePath,
          builder: (context, params) => YoutubeWidget(),
        ),
        FFRoute(
          name: ConditionsWidget.routeName,
          path: ConditionsWidget.routePath,
          builder: (context, params) => ConditionsWidget(),
        ),
        FFRoute(
          name: ProfilWidget.routeName,
          path: ProfilWidget.routePath,
          requireAuth: true,
          builder: (context, params) => ProfilWidget(),
        ),
        FFRoute(
          name: CustomerserviceWidget.routeName,
          path: CustomerserviceWidget.routePath,
          builder: (context, params) => CustomerserviceWidget(),
        ),
        FFRoute(
            name: VipWidget.routeName,
            path: VipWidget.routePath,
            builder: (context, params) => params.isEmpty
                ? NavBarPage(initialPage: 'VIP')
                : NavBarPage(
                    initialPage: 'VIP',
                    page: VipWidget(),
                  )),
        FFRoute(
          name: VipHistoryWidget.routeName,
          path: VipHistoryWidget.routePath,
          requireAuth: true,
          builder: (context, params) => const VipHistoryWidget(),
        ),
        FFRoute(
          name: PaymentRequestsWidget.routeName,
          path: PaymentRequestsWidget.routePath,
          requireAuth: true,
          builder: (context, params) => const PaymentRequestsWidget(),
        ),
        FFRoute(
          name: UpgradeWidget.routeName,
          path: UpgradeWidget.routePath,
          builder: (context, params) => UpgradeWidget(),
        ),
        FFRoute(
          name: HomeWidget.routeName,
          path: HomeWidget.routePath,
          builder: (context, params) {
            final query = params.state.uri.queryParameters;
            final bingoId = sharedDocumentId(query['bingoId']);
            if (bingoId != null) {
              final ticket = int.tryParse(query['ticket'] ?? '') ?? 0;
              return NavBarPage(
                key: ValueKey(('bingo', bingoId, ticket)),
                initialPage: 'Home',
                page: HomeWidget(
                    inTabShell: true, bingoId: bingoId, bingoTicket: ticket),
              );
            }
            return params.isEmpty ||
                    params.state.uri.queryParameters.containsKey('ref')
                ? NavBarPage(initialPage: 'Home')
                : const HomeWidget();
          },
        ),
        FFRoute(
          name: AccomplissementsWidget.routeName,
          path: AccomplissementsWidget.routePath,
          builder: (context, params) => AccomplissementsWidget(),
        )
      ].map((r) => r.toRoute(appStateNotifier)).toList(),
    );

extension NavParamExtensions on Map<String, String?> {
  Map<String, String> get withoutNulls => Map.fromEntries(
        entries
            .where((e) => e.value != null)
            .map((e) => MapEntry(e.key, e.value!)),
      );
}

extension NavigationExtensions on BuildContext {
  void goNamedAuth(
    String name,
    bool mounted, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    Object? extra,
    bool ignoreRedirect = false,
  }) =>
      !mounted || GoRouter.of(this).shouldRedirect(ignoreRedirect)
          ? null
          : goNamed(
              name,
              pathParameters: pathParameters,
              queryParameters: queryParameters,
              extra: extra,
            );

  void pushNamedAuth(
    String name,
    bool mounted, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    Object? extra,
    bool ignoreRedirect = false,
  }) =>
      !mounted || GoRouter.of(this).shouldRedirect(ignoreRedirect)
          ? null
          : pushNamed(
              name,
              pathParameters: pathParameters,
              queryParameters: queryParameters,
              extra: extra,
            );

  void safePop() {
    // If there is only one route on the stack, navigate to the initial
    // page instead of popping.
    if (canPop()) {
      pop();
    } else {
      go('/');
    }
  }
}

extension GoRouterExtensions on GoRouter {
  AppStateNotifier get appState => AppStateNotifier.instance;
  void prepareAuthEvent([bool ignoreRedirect = false]) =>
      appState.hasRedirect() && !ignoreRedirect
          ? null
          : appState.updateNotifyOnAuthChange(false);
  bool shouldRedirect(bool ignoreRedirect) =>
      !ignoreRedirect && appState.hasRedirect();
  void clearRedirectLocation() => appState.clearRedirectLocation();
  void setRedirectLocationIfUnset(String location) =>
      appState.updateNotifyOnAuthChange(false);
}

extension _GoRouterStateExtensions on GoRouterState {
  Map<String, dynamic> get extraMap =>
      extra != null ? extra as Map<String, dynamic> : {};
  Map<String, dynamic> get allParams => <String, dynamic>{}
    ..addAll(pathParameters)
    ..addAll(uri.queryParameters)
    ..addAll(extraMap);
  TransitionInfo get transitionInfo => extraMap.containsKey(kTransitionInfoKey)
      ? extraMap[kTransitionInfoKey] as TransitionInfo
      : TransitionInfo.appDefault();
}

class FFParameters {
  FFParameters(this.state, [this.asyncParams = const {}]);

  final GoRouterState state;
  final Map<String, Future<dynamic> Function(String)> asyncParams;

  Map<String, dynamic> futureParamValues = {};

  // Parameters are empty if the params map is empty or if the only parameter
  // present is the special extra parameter reserved for the transition info.
  bool get isEmpty =>
      state.allParams.isEmpty ||
      (state.allParams.length == 1 &&
          state.extraMap.containsKey(kTransitionInfoKey));
  bool isAsyncParam(MapEntry<String, dynamic> param) =>
      asyncParams.containsKey(param.key) && param.value is String;
  bool get hasFutures => state.allParams.entries.any(isAsyncParam);
  Future<bool> completeFutures() => Future.wait(
        state.allParams.entries.where(isAsyncParam).map(
          (param) async {
            final doc = await asyncParams[param.key]!(param.value)
                .onError((_, __) => null);
            if (doc != null) {
              futureParamValues[param.key] = doc;
              return true;
            }
            return false;
          },
        ),
      ).onError((_, __) => [false]).then((v) => v.every((e) => e));

  dynamic getParam<T>(
    String paramName,
    ParamType type, {
    bool isList = false,
    List<String>? collectionNamePath,
    StructBuilder<T>? structBuilder,
  }) {
    if (futureParamValues.containsKey(paramName)) {
      return futureParamValues[paramName];
    }
    if (!state.allParams.containsKey(paramName)) {
      return null;
    }
    final param = state.allParams[paramName];
    // Got parameter from `extras`, so just directly return it.
    if (param is! String) {
      return param;
    }
    // Return serialized value.
    return deserializeParam<T>(
      param,
      type,
      isList,
      collectionNamePath: collectionNamePath,
      structBuilder: structBuilder,
    );
  }
}

class FFRoute {
  const FFRoute({
    required this.name,
    required this.path,
    required this.builder,
    this.requireAuth = false,
    this.asyncParams = const {},
    this.routes = const [],
  });

  final String name;
  final String path;
  final bool requireAuth;
  final Map<String, Future<dynamic> Function(String)> asyncParams;
  final Widget Function(BuildContext, FFParameters) builder;
  final List<GoRoute> routes;

  GoRoute toRoute(AppStateNotifier appStateNotifier) => GoRoute(
        name: name,
        path: path,
        redirect: (context, state) {
          if (appStateNotifier.shouldRedirect) {
            final redirectLocation = appStateNotifier.getRedirectLocation();
            appStateNotifier.clearRedirectLocation();
            return redirectLocation;
          }

          if (requireAuth && !appStateNotifier.loggedIn) {
            appStateNotifier.setRedirectLocationIfUnset(state.uri.toString());
            return '/authentification';
          }
          return null;
        },
        pageBuilder: (context, state) {
          fixStatusBarOniOS16AndBelow(context);
          final ffParams = FFParameters(state, asyncParams);
          final page = ffParams.hasFutures
              ? FutureBuilder(
                  future: ffParams.completeFutures(),
                  builder: (context, _) => builder(context, ffParams),
                )
              : builder(context, ffParams);
          final child = appStateNotifier.loading
              ? Container(
                  color: Colors.transparent,
                  child: Center(
                    child: Image(
                      image: StartupImages.logo,
                      width: MediaQuery.sizeOf(context).width * 0.45,
                      fit: BoxFit.contain,
                    ),
                  ),
                )
              : page;

          final transitionInfo = state.transitionInfo;
          return transitionInfo.hasTransition
              ? CustomTransitionPage(
                  key: state.pageKey,
                  name: state.name,
                  child: child,
                  transitionDuration: transitionInfo.duration,
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          PageTransition(
                    type: transitionInfo.transitionType,
                    duration: transitionInfo.duration,
                    reverseDuration: transitionInfo.duration,
                    alignment: transitionInfo.alignment,
                    child: child,
                  ).buildTransitions(
                    context,
                    animation,
                    secondaryAnimation,
                    child,
                  ),
                )
              : MaterialPage(
                  key: state.pageKey, name: state.name, child: child);
        },
        routes: routes,
      );
}

class TransitionInfo {
  const TransitionInfo({
    required this.hasTransition,
    this.transitionType = PageTransitionType.fade,
    this.duration = const Duration(milliseconds: 300),
    this.alignment,
  });

  final bool hasTransition;
  final PageTransitionType transitionType;
  final Duration duration;
  final Alignment? alignment;

  static TransitionInfo appDefault() => TransitionInfo(hasTransition: false);
}

class RootPageContext {
  const RootPageContext(this.isRootPage, [this.errorRoute]);
  final bool isRootPage;
  final String? errorRoute;

  static bool isInactiveRootPage(BuildContext context) {
    final rootPageContext = context.read<RootPageContext?>();
    final isRootPage = rootPageContext?.isRootPage ?? false;
    final location = GoRouterState.of(context).uri.toString();
    return isRootPage &&
        location != '/' &&
        location != rootPageContext?.errorRoute;
  }

  static Widget wrap(Widget child, {String? errorRoute}) => Provider.value(
        value: RootPageContext(true, errorRoute),
        child: child,
      );
}

extension GoRouterLocationExtension on GoRouter {
  String getCurrentLocation() {
    final RouteMatch lastMatch = routerDelegate.currentConfiguration.last;
    final RouteMatchList matchList = lastMatch is ImperativeRouteMatch
        ? lastMatch.matches
        : routerDelegate.currentConfiguration;
    return matchList.uri.toString();
  }
}
