class GymPlansResponse {
  final bool? success;
  final int? totalPlans;
  final List<GymPlan>? data;

  /// Plans no longer offered; they can be offered again.
  final List<GymPlan> disabledPlans;

  GymPlansResponse({
    this.success,
    this.totalPlans,
    this.data,
    this.disabledPlans = const [],
  });

  factory GymPlansResponse.fromJson(Map<String, dynamic> json) {
    return GymPlansResponse(
      success: json['success'] as bool?,
      totalPlans: json['totalPlans'] as int?,
      data: json['data'] != null
          ? (json['data'] as List)
          .map((e) => GymPlan.fromJson(e))
          .toList()
          : [],
      disabledPlans: [
        for (final p in json['disabledPlans'] as List? ?? []) GymPlan.fromJson(p),
      ],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'totalPlans': totalPlans,
      'data': data?.map((e) => e.toJson()).toList(),
      'disabledPlans': disabledPlans.map((e) => e.toJson()).toList(),
    };
  }
}

class GymPlan {
  final String? id;
  final String? owner;
  final String? gym;
  final String? planName;
  final int? durationInMonths;
  final int? price;
  final String? description;
  final bool? isActive;

  /// Members with an active membership on this plan; null from an older server.
  final int? memberCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int? v;

  GymPlan({
    this.id,
    this.owner,
    this.gym,
    this.planName,
    this.durationInMonths,
    this.price,
    this.description,
    this.isActive,
    this.memberCount,
    this.createdAt,
    this.updatedAt,
    this.v,
  });

  factory GymPlan.fromJson(Map<String, dynamic> json) {
    return GymPlan(
      id: json['_id'] as String?,
      owner: json['owner'] as String?,
      gym: json['gym'] as String?,
      planName: json['planName'] as String?,
      durationInMonths: (json['durationInMonths'] as num?)?.toInt(),
      price: (json['price'] as num?)?.round(), // never crash on a decimal
      description: json['description'] as String?,
      isActive: json['isActive'] as bool?,
      memberCount: (json['memberCount'] as num?)?.toInt(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'])
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'])
          : null,
      v: json['__v'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'owner': owner,
      'gym': gym,
      'planName': planName,
      'durationInMonths': durationInMonths,
      'price': price,
      'description': description,
      'isActive': isActive,
      'memberCount': memberCount,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      '__v': v,
    };
  }
}