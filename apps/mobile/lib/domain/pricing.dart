num suggestedMonthlyFee({required String priceTier, required num drumsPrice, required num standardPrice}) =>
    priceTier == 'drums' ? drumsPrice : standardPrice;

/// Keeps a due day the owner picked by hand; only follows the start date while it still matched it.
int dueDayAfterStartChange({required int currentDueDay, required DateTime oldStart, required DateTime newStart}) =>
    currentDueDay == oldStart.day ? newStart.day : currentDueDay;
