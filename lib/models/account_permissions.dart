import 'registration_data.dart';

enum AppFeaturePermission {
  exploreLearningGuides,
  browseCommunities,
  createCommunity,
  buildBikeProfile,
  bookBikeFit,
  manageFittingPractice,
  submitFitterCredentials,
  connectWithFitClients,
}

class AccountPermissions {
  AccountPermissions._();

  static const Set<AppFeaturePermission> _aspirantPermissions = {
    AppFeaturePermission.exploreLearningGuides,
    AppFeaturePermission.browseCommunities,
  };

  static const Set<AppFeaturePermission> _cyclistPermissions = {
    AppFeaturePermission.exploreLearningGuides,
    AppFeaturePermission.browseCommunities,
    AppFeaturePermission.createCommunity,
    AppFeaturePermission.buildBikeProfile,
    AppFeaturePermission.bookBikeFit,
  };

  static const Set<AppFeaturePermission> _fitterPermissions = {
    AppFeaturePermission.exploreLearningGuides,
    AppFeaturePermission.browseCommunities,
    AppFeaturePermission.createCommunity,
    AppFeaturePermission.manageFittingPractice,
    AppFeaturePermission.submitFitterCredentials,
    AppFeaturePermission.connectWithFitClients,
  };

  static Set<AppFeaturePermission> permissionsForRole(AccountRole role) {
    switch (role) {
      case AccountRole.aspirant:
        return _aspirantPermissions;
      case AccountRole.cyclist:
        return _cyclistPermissions;
      case AccountRole.fitter:
        return _fitterPermissions;
    }
  }

  static Set<AppFeaturePermission> permissionsForRoles(
    Iterable<AccountRole> roles,
  ) {
    final result = <AppFeaturePermission>{};
    for (final role in roles) {
      result.addAll(permissionsForRole(role));
    }
    return Set<AppFeaturePermission>.unmodifiable(result);
  }

  static bool hasPermission(
    Iterable<AccountRole> roles,
    AppFeaturePermission permission,
  ) {
    for (final role in roles) {
      if (permissionsForRole(role).contains(permission)) {
        return true;
      }
    }
    return false;
  }

  static bool hasPermissionInActiveRole({
    required Iterable<AccountRole> accountRoles,
    required AccountRole activeRole,
    required AppFeaturePermission permission,
  }) {
    if (!accountRoles.contains(activeRole)) {
      return false;
    }
    return permissionsForRole(activeRole).contains(permission);
  }
}
