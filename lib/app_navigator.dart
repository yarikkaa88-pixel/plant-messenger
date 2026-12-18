import 'package:flutter/material.dart';

/// Навигатор всего приложения: нужен сервисам, которые открывают экраны
/// сами (например, входящий звонок приходит, когда человек листает чаты).
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
