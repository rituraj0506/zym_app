import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zymmanagement/login_screen.dart';
import 'package:zymmanagement/owner/dashboard_screen.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_by_date_cubit.dart';
import 'package:zymmanagement/owner/features/attendance/presentation/cubit/attendance_cubit.dart';
import 'package:zymmanagement/owner/features/expiredplan/presentation/cubit/expired_plan_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/transaction_details_cubit.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/search_member_cubit.dart';
import 'package:zymmanagement/owner/features/fee/cubit/member_fee_cubit.dart';
import 'package:zymmanagement/owner/features/sendnotification/presentation/cubit/send_notification_cubit.dart';
import 'package:zymmanagement/splash_screen.dart';
import 'package:zymmanagement/theme/app_theme.dart';
import 'package:zymmanagement/user/api_service/fcm_api_service.dart';
import 'package:zymmanagement/user/api_service/fcm_service.dart';
import 'package:zymmanagement/user/api_service/notification_service.dart';
import 'package:zymmanagement/user/dashboard_container.dart';
import 'package:zymmanagement/user/features/home/presentation/cubit/user_dashboard_cubit.dart';
import 'package:zymmanagement/user/features/profile/presentation/cubit/user_profile_cubit.dart';
import 'network/secure_storge.dart';
import 'network/connection_status.dart';
import 'network/dio_client.dart';
import 'network/session.dart';
import 'session_end.dart';
import 'account_paused_page.dart';
import 'owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'owner/features/home/presentation/pages/owner_dashboard_page.dart';
import 'owner/features/member/presentation/cubit/active_member_cubit.dart';
import 'owner/features/member/presentation/cubit/inactive_member_cubit.dart';
import 'owner/features/member/presentation/cubit/member_cubit.dart';
import 'owner/features/plan/presentation/cubit/plan_cubit.dart';
import 'owner/features/profile/presentation/cubit/gym_profile_cubit.dart';

// void main() {
//   runApp(
//     const MyApp(),
//   );
// }


import 'package:zymmanagement/user/features/notification/presentation/cubit/user_notification_cubit.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
    RemoteMessage message) async {

  await Firebase.initializeApp();

  print(
    "BACKGROUND MESSAGE => ${message.notification?.title ?? message.data['title']}",
  );

  if (message.notification == null && message.data.isNotEmpty) {
    await NotificationService.showNotification(
      id: FCMService.notificationId(message),
      title: message.data['title'] ?? "Gym Notification",
      body: message.data['body'] ?? message.data['message'] ?? "",
    );
  }
}


Future<void> main() async {

  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();

  Session.onEnded = showLoginAfterSessionEnd;
  DioClient.wakeServer();

  await NotificationService.initialize();

  FirebaseMessaging.onBackgroundMessage(
    firebaseMessagingBackgroundHandler,
  );

  FirebaseMessaging.instance
      .onTokenRefresh
      .listen((newToken) async {

    final jwt =
    await SecureStorageService.getToken();

    if (jwt != null &&
        jwt.isNotEmpty) {

      await FcmApiServices
          .saveFcmToken(newToken);
    }
  });

  runApp(
    const MyApp(),
  );
}

// Future<void> main() async {
//
//   WidgetsFlutterBinding.ensureInitialized();
//
//   await Firebase.initializeApp();
//   FirebaseMessaging.instance
//       .onTokenRefresh
//       .listen((newToken) async {
//
//     final jwt =
//     await SecureStorageService.getToken();
//
//     if (jwt != null &&
//         jwt.isNotEmpty) {
//
//       await FcmApiServices
//           .saveFcmToken(newToken);
//     }
//
//   });
//
//
//   runApp(
//     const MyApp(),
//   );
// }




class MyApp extends StatelessWidget {

  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {

    return MultiBlocProvider(

      providers: [

        BlocProvider(
          create: (_) =>
              OwnerDashboardCubit(),
        ),

        BlocProvider(
          create: (_) => UserDashboardCubit(),
        ),

        BlocProvider(
          create: (_) => UserNotificationCubit(),
        ),

        BlocProvider(
          create: (_) =>
              GymProfileCubit(),
        ),

        BlocProvider(
          create: (_) => PlanCubit(),
        ),

        BlocProvider(
          create: (_) => MemberCubit(),
      ),

        BlocProvider(
          create: (_) => SearchMemberCubit(),
        ),

        BlocProvider(
          create: (_) => ActiveMemberCubit(),
        ),

        BlocProvider(
          create: (_) => InActiveMemberCubit(),
        ),

        BlocProvider(
          create: (_) => UserProfileCubit(),
        ),

        BlocProvider(
          create: (_) => AttendanceCubit(),
        ),

        BlocProvider(
          create: (_) => ExpiredPlanCubit(),
        ),

        BlocProvider(
          create: (_) => AttendanceByDateCubit(),
        ),

        BlocProvider(
          create: (_) => SendNotificationCubit(),
        ),

        BlocProvider(
          create: (_) => MemberFeeCubit(),
        ),

        BlocProvider(
          create: (_) => TransactionDetailsCubit(),
        ),
      ],

      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        builder: (_, child) => ConnectionBar(child: AccountPausedGate(child: child!)),
        title: 'GymFlow',
        debugShowCheckedModeBanner:
        false,

        theme: AppTheme.lightTheme,

        initialRoute: '/splash',

        routes: {

          '/splash': (context) =>
          const SplashScreen(),

          '/login': (context) =>
          const LoginScreen(),

          '/dashboardScreen':
              (context) =>
              DashboardScreen(),

          '/ownerDashboard':
              (context) =>
              OwnerDashboardPage(),

          // User
          '/dashboardContainer':
              (context) =>
              DashboardContainer(),
        },
      ),
    );
  }
}