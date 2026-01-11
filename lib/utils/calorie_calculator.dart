class CalorieCalculator {
  // Harris-Benedict BMR Formula
  static double calculateBMR({
    required int weightKg,
    required int heightCm,
    required int age,
    required String gender,
  }) {
    if (gender.toLowerCase() == 'male') {
      return 88.362 + (13.397 * weightKg) + (4.799 * heightCm) - (5.677 * age);
    } else {
      return 447.593 + (9.247 * weightKg) + (3.098 * heightCm) - (4.330 * age);
    }
  }

  static double calculateCalories({
    required int steps,
    required int weightKg,
    required int heightCm, // Used to estimate stride length
  }) {
    // 1. Calculate Stride Length (approx 0.413 * height for women, 0.415 for men - averaging to 0.414)
    double strideLengthMeters = heightCm * 0.414 / 100;
    double distanceKm = (steps * strideLengthMeters) / 1000;

    // 2. MET value for walking (approx 3.5 for moderate walking)
    // Formula: Kcal/min = (METs * 3.5 * Weight in kg) / 200
    // But we have steps, not time directly.
    // Simpler approximation: Calories = Steps * K
    // K depends on weight.
    // Factor: ~0.04 - 0.05 kcal per step for average person.

    // Let's use a slightly more dynamic approach based on weight.
    // Cal = Distance(km) * Weight(kg) * Factor (approx 0.9 for running, 0.5-0.7 for walking)
    // Walking factor ~0.5

    double calories = distanceKm * weightKg * 0.5;

    return calories; // Active calories
  }
}
