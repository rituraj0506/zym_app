class OwnerDashboardResponse {
  final bool? success;
  final OwnerDashboardData? data;

  OwnerDashboardResponse({this.success, this.data});

  factory OwnerDashboardResponse.fromJson(Map<String, dynamic> json) {
    return OwnerDashboardResponse(
      success: json["success"],
      data: json["data"] != null
          ? OwnerDashboardData.fromJson(json["data"])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {"success": success, "data": data?.toJson()};
  }
}

class OwnerDashboardData {
  final OwnerModel? owner;
  final GymModel? gym;
  final StatsModel? stats;
  final List<DashboardMember> expiringMembers;
  final List<DashboardCheckIn> recentCheckIns;

  OwnerDashboardData({
    this.owner,
    this.gym,
    this.stats,
    this.expiringMembers = const [],
    this.recentCheckIns = const [],
  });

  factory OwnerDashboardData.fromJson(Map<String, dynamic> json) {
    return OwnerDashboardData(
      owner: json["owner"] != null ? OwnerModel.fromJson(json["owner"]) : null,

      gym: json["gym"] != null ? GymModel.fromJson(json["gym"]) : null,

      stats: json["stats"] != null ? StatsModel.fromJson(json["stats"]) : null,

      expiringMembers: (json["expiringMembers"] as List? ?? [])
          .whereType<Map>()
          .map((e) => DashboardMember.fromJson(Map<String, dynamic>.from(e)))
          .toList(),

      recentCheckIns: (json["recentCheckIns"] as List? ?? [])
          .whereType<Map>()
          .map((e) => DashboardCheckIn.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "owner": owner?.toJson(),
      "gym": gym?.toJson(),
      "stats": stats?.toJson(),
      "expiringMembers": expiringMembers.map((e) => e.toJson()).toList(),
      "recentCheckIns": recentCheckIns.map((e) => e.toJson()).toList(),
    };
  }
}

class OwnerModel {
  final String? id;
  final String? name;
  final String? email;
  final String? mobNo;
  final String? role;
  final DateTime? subscriptionExpiryDate;
  final bool? isBlocked;

  OwnerModel({
    this.id,
    this.name,
    this.email,
    this.mobNo,
    this.role,
    this.subscriptionExpiryDate,
    this.isBlocked,
  });

  factory OwnerModel.fromJson(Map<String, dynamic> json) {
    return OwnerModel(
      id: json["_id"],
      name: json["name"],
      email: json["email"],
      mobNo: json["mobNo"],
      role: json["role"],
      subscriptionExpiryDate: json["subscriptionExpiryDate"] != null
          ? DateTime.parse(json["subscriptionExpiryDate"])
          : null,
      isBlocked: json["isBlocked"] as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "_id": id,
      "name": name,
      "email": email,
      "mobNo": mobNo,
      "role": role,
      "subscriptionExpiryDate": subscriptionExpiryDate?.toIso8601String(),
      "isBlocked": isBlocked,
    };
  }
}

class GymModel {
  final String? id;
  final String? gymName;
  final String? gymImage;
  final String? address;
  final String? city;
  final String? state;
  final String? pincode;
  final String? openingTime;
  final String? closingTime;

  GymModel({
    this.id,
    this.gymName,
    this.gymImage,
    this.address,
    this.city,
    this.state,
    this.pincode,
    this.openingTime,
    this.closingTime,
  });

  factory GymModel.fromJson(Map<String, dynamic> json) {
    return GymModel(
      id: json["_id"],
      gymName: json["gymName"],
      gymImage: json["gymImage"],
      address: json["address"],
      city: json["city"],
      state: json["state"],
      pincode: json["pincode"],
      openingTime: json["openingTime"],
      closingTime: json["closingTime"],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "_id": id,
      "gymName": gymName,
      "gymImage": gymImage,
      "address": address,
      "city": city,
      "state": state,
      "pincode": pincode,
      "openingTime": openingTime,
      "closingTime": closingTime,
    };
  }
}

class StatsModel {
  final int? totalMembers;
  final int? activeMembers;
  final int? expiredPlans;
  final int? checkInsToday;
  final int? presentInsideGym;
  final int? expiringSoon;
  final num? todayCollection;
  final num? monthCollection;

  StatsModel({
    this.totalMembers,
    this.activeMembers,
    this.expiredPlans,
    this.checkInsToday,
    this.presentInsideGym,
    this.expiringSoon,
    this.todayCollection,
    this.monthCollection,
  });

  factory StatsModel.fromJson(Map<String, dynamic> json) {
    return StatsModel(
      totalMembers: json["totalMembers"],
      activeMembers: json["activeMembers"],
      expiredPlans: json["expiredPlans"],
      checkInsToday: json["checkInsToday"],
      presentInsideGym: json["presentInsideGym"],
      expiringSoon: json["expiringSoon"],
      todayCollection: json["todayCollection"],
      monthCollection: json["monthCollection"],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "totalMembers": totalMembers,
      "activeMembers": activeMembers,
      "expiredPlans": expiredPlans,
      "checkInsToday": checkInsToday,
      "presentInsideGym": presentInsideGym,
      "expiringSoon": expiringSoon,
      "todayCollection": todayCollection,
      "monthCollection": monthCollection,
    };
  }
}

DateTime? _date(dynamic v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// A member whose plan ends soon (dashboard "Needs attention").
class DashboardMember {
  final String? id;
  final String? name;
  final String? mobNo;
  final String? profilePhoto;
  final DateTime? expiryDate;

  DashboardMember({
    this.id,
    this.name,
    this.mobNo,
    this.profilePhoto,
    this.expiryDate,
  });

  factory DashboardMember.fromJson(Map<String, dynamic> json) {
    return DashboardMember(
      id: json["_id"],
      name: json["name"],
      mobNo: json["mobNo"],
      profilePhoto: json["profilePhoto"],
      expiryDate: _date(json["expiryDate"]),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "_id": id,
      "name": name,
      "mobNo": mobNo,
      "profilePhoto": profilePhoto,
      "expiryDate": expiryDate?.toUtc().toIso8601String(),
    };
  }
}

/// One of today's latest check-ins.
class DashboardCheckIn {
  final String? id;
  final String? memberId;
  final String? name;
  final String? profilePhoto;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String? source;

  DashboardCheckIn({
    this.id,
    this.memberId,
    this.name,
    this.profilePhoto,
    this.checkInTime,
    this.checkOutTime,
    this.source,
  });

  factory DashboardCheckIn.fromJson(Map<String, dynamic> json) {
    return DashboardCheckIn(
      id: json["_id"],
      memberId: json["memberId"],
      name: json["name"],
      profilePhoto: json["profilePhoto"],
      checkInTime: _date(json["checkInTime"]),
      checkOutTime: _date(json["checkOutTime"]),
      source: json["source"],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "_id": id,
      "memberId": memberId,
      "name": name,
      "profilePhoto": profilePhoto,
      "checkInTime": checkInTime?.toUtc().toIso8601String(),
      "checkOutTime": checkOutTime?.toUtc().toIso8601String(),
      "source": source,
    };
  }
}
