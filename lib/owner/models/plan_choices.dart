import 'gym_plan_response.dart';

/// The plans a gym can add: months → name (the server uses the same list). Older plans
/// with another length or name keep working for their members.
const planChoices = {1: 'Monthly', 3: '3 Months', 6: '6 Months', 12: '1 Year'};

/// "Monthly"; an older plan also shows its length: "Summer Offer (2 mo)".
String planLabel(GymPlan plan) {
  final months = plan.durationInMonths ?? 1;
  final name = plan.planName ?? 'Plan';
  return name == planChoices[months] ? name : '$name ($months mo)';
}
