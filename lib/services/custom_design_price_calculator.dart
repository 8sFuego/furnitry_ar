/// Service to calculate estimated price for custom furniture designs
/// based on dimensions, furniture type, materials, finishes, fabrics, and add-ons
class CustomDesignPriceCalculator {
  // Base price per cubic unit (in cm³) for each furniture type
  // Budget-friendly rates
  static const Map<String, double> _basePricePerCm3 = {
    'chair': 0.05,      // ₱0.05 per cm³ (reduced from 0.15)
    'table': 0.04,      // ₱0.04 per cm³ (reduced from 0.12)
    'bed': 0.03,        // ₱0.03 per cm³ (reduced from 0.10)
    'bench': 0.04,      // ₱0.04 per cm³ (reduced from 0.13)
    'drawer': 0.06,     // ₱0.06 per cm³ (reduced from 0.18)
  };

  // Material cost multipliers (multiplies base price)
  static const Map<String, double> _materialMultipliers = {
    'wood': 1.0,        // Base
    'metal': 1.2,       // 20% more expensive
    'plastic': 0.8,     // 20% cheaper
    'glass': 1.5,       // 50% more expensive
    'other': 1.0,       // Base
  };

  // Finish cost multipliers
  static const Map<String, double> _finishMultipliers = {
    'varnish': 1.1,     // 10% more
    'stain': 1.15,      // 15% more
    'paint': 1.05,      // 5% more
    'lacquer': 1.2,     // 20% more
    'oil': 1.08,        // 8% more
    'wax': 1.1,         // 10% more
    'powder_coating': 1.25, // 25% more
    'anodizing': 1.3,   // 30% more
    'other': 1.0,       // Base
  };

  // Fabric cost per square meter (for upholstered furniture) - budget-friendly
  static const Map<String, double> _fabricCostPerSqm = {
    'cotton': 200.0,    // ₱200 per sqm (reduced from 500)
    'leather': 800.0,   // ₱800 per sqm (reduced from 2000)
    'polyester': 150.0, // ₱150 per sqm (reduced from 400)
    'velvet': 300.0,    // ₱300 per sqm (reduced from 800)
    'linen': 250.0,     // ₱250 per sqm (reduced from 600)
    'silk': 600.0,      // ₱600 per sqm (reduced from 1500)
    'wool': 400.0,      // ₱400 per sqm (reduced from 1000)
    'synthetic': 120.0, // ₱120 per sqm (reduced from 350)
    'other': 200.0,     // ₱200 per sqm (default, reduced from 500)
  };

  // Minimum base price for any custom design
  static const double _minimumPrice = 1000.0; // ₱1000 minimum (reduced from 2000)

  // Labor cost multiplier (applied to material cost) - reduced
  static const double _laborMultiplier = 1.3; // 30% labor cost (reduced from 50%)

  /// Calculate estimated price based on specifications
  /// 
  /// Parameters:
  /// - width, height, depth: Dimensions in the specified unit
  /// - unit: 'cm', 'm', 'mm', 'inch', 'ft'
  /// - furnitureType: 'chair', 'table', 'bed', 'bench', 'drawer'
  /// - materialType: 'wood', 'metal', 'plastic', 'glass', 'other'
  /// - finishType: finish type from finishes table
  /// - fabricType: fabric type (only for upholstered furniture)
  /// - addOnPrices: List of add-on prices to add
  static double calculateEstimatedPrice({
    double? width,
    double? height,
    double? depth,
    String unit = 'cm',
    String? furnitureType,
    String? materialType,
    String? finishType,
    String? fabricType,
    List<double> addOnPrices = const [],
  }) {
    // If no dimensions provided, return minimum price
    if (width == null || height == null || depth == null ||
        width <= 0 || height <= 0 || depth <= 0) {
      return _minimumPrice;
    }

    // Convert all dimensions to cm for calculation
    double widthCm = _convertToCm(width, unit);
    double heightCm = _convertToCm(height, unit);
    double depthCm = _convertToCm(depth, unit);

    // Calculate volume in cm³
    double volumeCm3 = widthCm * heightCm * depthCm;

    // Get base price per cm³ for furniture type
    double basePricePerCm3 = _basePricePerCm3[furnitureType] ?? 0.12; // Default to table rate

    // Calculate base material cost
    double baseMaterialCost = volumeCm3 * basePricePerCm3;

    // Apply material multiplier
    double materialMultiplier = _materialMultipliers[materialType] ?? 1.0;
    double materialCost = baseMaterialCost * materialMultiplier;

    // Apply finish multiplier
    double finishMultiplier = _finishMultipliers[finishType] ?? 1.0;
    double finishCost = materialCost * (finishMultiplier - 1.0) * 0.3; // Finish is 30% of material cost

    // Calculate fabric cost (for upholstered furniture)
    double fabricCost = 0.0;
    if (fabricType != null) {
      // Estimate fabric area needed (simplified: surface area of seating/backing)
      // For chairs/beds/benches, estimate based on dimensions
      double fabricAreaSqm = _estimateFabricArea(widthCm, heightCm, depthCm, furnitureType);
      double costPerSqm = _fabricCostPerSqm[fabricType] ?? 500.0;
      fabricCost = fabricAreaSqm * costPerSqm;
    }

    // Add labor cost (50% of material cost)
    double laborCost = materialCost * (_laborMultiplier - 1.0);

    // Calculate total before add-ons
    double total = materialCost + finishCost + fabricCost + laborCost;

    // Add add-on prices
    for (double addOnPrice in addOnPrices) {
      total += addOnPrice;
    }

    // Ensure minimum price
    if (total < _minimumPrice) {
      total = _minimumPrice;
    }

    // Round to 2 decimal places
    return double.parse(total.toStringAsFixed(2));
  }

  /// Convert dimension from given unit to cm
  static double _convertToCm(double value, String unit) {
    switch (unit.toLowerCase()) {
      case 'cm':
        return value;
      case 'm':
        return value * 100;
      case 'mm':
        return value / 10;
      case 'inch':
        return value * 2.54;
      case 'ft':
        return value * 30.48;
      default:
        return value; // Assume cm if unknown
    }
  }

  /// Estimate fabric area needed in square meters
  /// This is a simplified calculation based on furniture type
  static double _estimateFabricArea(double widthCm, double heightCm, double depthCm, String? furnitureType) {
    // Convert cm to meters (height not used in simplified calculation)
    double widthM = widthCm / 100;
    double depthM = depthCm / 100;

    switch (furnitureType) {
      case 'chair':
        // Estimate: seat area + back area + armrests (if any)
        // Simplified: 2 * (width * depth) for seat and back
        return (widthM * depthM) * 2.5; // Include some padding
      case 'bed':
        // Estimate: mattress top area + headboard area
        return (widthM * depthM) + (widthM * 0.5); // Bed area + headboard
      case 'bench':
        // Similar to chair but longer
        return (widthM * depthM) * 2.0;
      default:
        // Default: assume 2x the base area
        return (widthM * depthM) * 2.0;
    }
  }

  /// Get price breakdown for display
  static Map<String, double> getPriceBreakdown({
    double? width,
    double? height,
    double? depth,
    String unit = 'cm',
    String? furnitureType,
    String? materialType,
    String? finishType,
    String? fabricType,
    List<double> addOnPrices = const [],
  }) {
    if (width == null || height == null || depth == null ||
        width <= 0 || height <= 0 || depth <= 0) {
      return {
        'base': 0.0,
        'material': 0.0,
        'finish': 0.0,
        'fabric': 0.0,
        'labor': 0.0,
        'addOns': 0.0,
        'total': _minimumPrice,
      };
    }

    // Convert to cm
    double widthCm = _convertToCm(width, unit);
    double heightCm = _convertToCm(height, unit);
    double depthCm = _convertToCm(depth, unit);
    double volumeCm3 = widthCm * heightCm * depthCm;

    // Base calculations
    double basePricePerCm3 = _basePricePerCm3[furnitureType] ?? 0.12;
    double baseMaterialCost = volumeCm3 * basePricePerCm3;
    double materialMultiplier = _materialMultipliers[materialType] ?? 1.0;
    double materialCost = baseMaterialCost * materialMultiplier;

    // Finish
    double finishMultiplier = _finishMultipliers[finishType] ?? 1.0;
    double finishCost = materialCost * (finishMultiplier - 1.0) * 0.3;

    // Fabric
    double fabricCost = 0.0;
    if (fabricType != null) {
      double fabricAreaSqm = _estimateFabricArea(widthCm, heightCm, depthCm, furnitureType);
      double costPerSqm = _fabricCostPerSqm[fabricType] ?? 500.0;
      fabricCost = fabricAreaSqm * costPerSqm;
    }

    // Labor
    double laborCost = materialCost * (_laborMultiplier - 1.0);

    // Add-ons
    double addOnsTotal = addOnPrices.fold(0.0, (sum, price) => sum + price);

    // Total
    double total = materialCost + finishCost + fabricCost + laborCost + addOnsTotal;
    if (total < _minimumPrice) {
      total = _minimumPrice;
    }

    return {
      'base': baseMaterialCost,
      'material': materialCost,
      'finish': finishCost,
      'fabric': fabricCost,
      'labor': laborCost,
      'addOns': addOnsTotal,
      'total': double.parse(total.toStringAsFixed(2)),
    };
  }
}

