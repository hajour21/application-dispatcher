import 'package:flutter/material.dart';
import '../../models/user.dart';
import '../../models/city.dart';
import 'admin_helpers.dart';

class AdminCityGridItem extends StatelessWidget {
  final City city;
  final List<User> users;
  final Future<void> Function(String userId, String? cityId) onAssign;
  final Future<void> Function(City city)? onDeleteCity;

  const AdminCityGridItem({
    super.key,
    required this.city,
    required this.users,
    required this.onAssign,
    this.onDeleteCity,
  });

  @override
  Widget build(BuildContext context) {
    final cityUsers = users.where((u) => u.cityId == city.id).toList();

    return DragTarget<User>(
      onWillAccept: (u) => u != null && u.cityId != city.id,
      onAccept: (u) async => await onAssign(u.id, city.id),
      builder: (context, candidate, rejected) {
        final isActive = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isActive ? const Color(0xFF1A237E) : Colors.grey.shade200,
              width: isActive ? 3 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: isActive
                    ? const Color(0xFF1A237E).withOpacity(0.2)
                    : Colors.black.withOpacity(0.06),
                blurRadius: isActive ? 16 : 8,
                offset: Offset(0, isActive ? 6 : 3),
              ),
            ],
          ),
          clipBehavior: Clip.hardEdge, // au cas où quelque chose dépasse
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SizedBox.expand(
                // IMPORTANT : force la carte à respecter les contraintes
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    _buildModernHeader(
                      context,
                      cityUsers,
                      isActive,
                      constraints,
                    ),
                    Expanded(
                      child: _buildContent(
                        context,
                        cityUsers,
                        isActive,
                        constraints,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  // Header moderne avec gradient - adaptatif
  Widget _buildModernHeader(
      BuildContext context,
      List<User> cityUsers,
      bool isActive,
      BoxConstraints constraints,
      ) {
    final isSmall = constraints.maxWidth < 200;
    final isMedium = constraints.maxWidth >= 200 && constraints.maxWidth < 280;
    final isVerySmallHeight = constraints.maxHeight < 180;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 8 : 12,
        vertical: isSmall ? 8 : (isVerySmallHeight ? 9 : 10),
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isActive
              ? const [Color(0xFF1A237E), Color(0xFF0D47A1)]
              : const [Color(0xFF1A237E), Color(0xFF283593)],
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(15),
          topRight: Radius.circular(15),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A237E).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Icône de la ville - adaptative
              if (!isSmall && !isVerySmallHeight)
                Container(
                  padding: EdgeInsets.all(isSmall ? 5 : 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.location_city_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              if (!isSmall && !isVerySmallHeight)
                SizedBox(width: isSmall ? 5 : 8),

              // Nom de la ville
              Expanded(
                child: Text(
                  city.name,
                  style: TextStyle(
                    fontSize: isSmall ? 11 : (isMedium ? 12 : 14),
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.2,
                    height: 1.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              SizedBox(width: isSmall ? 5 : 6),

              // Bouton supprimer la ville
              if (onDeleteCity != null)
                Container(
                  width: isSmall ? 24 : 28,
                  height: isSmall ? 24 : 28,
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.red.shade300,
                      width: 1,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => _confirmDelete(context),
                      child: Icon(
                        Icons.delete_outline,
                        size: isSmall ? 14 : 16,
                        color: Colors.red.shade100,
                      ),
                    ),
                  ),
                ),

              SizedBox(width: isSmall ? 5 : 6),

              // Badge compteur
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isSmall ? 5 : 7,
                  vertical: isSmall ? 2 : 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.people_rounded,
                      size: 13,
                      color: Color(0xFF1A237E),
                    ),
                    SizedBox(width: isSmall ? 2 : 3),
                    Text(
                      '${cityUsers.length}',
                      style: TextStyle(
                        color: const Color(0xFF1A237E),
                        fontWeight: FontWeight.bold,
                        fontSize: isSmall ? 10 : 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Bouton supprimer texte si ville vide
          if (cityUsers.isEmpty && onDeleteCity != null && !isVerySmallHeight) ...[
            SizedBox(height: isSmall ? 5 : 6),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _confirmDelete(context),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isSmall ? 6 : 8,
                    vertical: isSmall ? 4 : 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Colors.red.shade300,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.delete_outline,
                        size: isSmall ? 11 : 12,
                        color: Colors.red.shade100,
                      ),
                      SizedBox(width: isSmall ? 3 : 5),
                      Text(
                        'Supprimer',
                        style: TextStyle(
                          color: Colors.red.shade100,
                          fontSize: isSmall ? 9 : 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Contenu de la carte
  Widget _buildContent(
      BuildContext context,
      List<User> cityUsers,
      bool isActive,
      BoxConstraints constraints,
      ) {
    if (cityUsers.isEmpty) {
      return _buildEmptyState(isActive, constraints);
    }

    final isSmall = constraints.maxWidth < 200;

    return ListView.separated(
      padding: EdgeInsets.all(isSmall ? 6 : 10),
      itemCount: cityUsers.length,
      physics: const BouncingScrollPhysics(), // la liste scroll dans la carte
      separatorBuilder: (_, __) => SizedBox(height: isSmall ? 5 : 6),
      itemBuilder: (context, i) => _buildUserCard(cityUsers[i], constraints),
    );
  }

  // État vide
  // État vide
  Widget _buildEmptyState(bool isActive, BoxConstraints constraints) {
    final isSmall = constraints.maxWidth < 200;
    final isVerySmallHeight = constraints.maxHeight < 180;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          // On force au moins la hauteur de la carte
          minHeight: constraints.maxHeight,
        ),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: EdgeInsets.all(isSmall ? 10 : 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: EdgeInsets.all(isSmall ? 10 : 14),
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFF1A237E).withOpacity(0.1)
                        : Colors.grey.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isActive
                        ? Icons.cloud_upload_rounded
                        : Icons.person_add_alt_rounded,
                    size: isSmall ? 24 : (isVerySmallHeight ? 28 : 36),
                    color: isActive
                        ? const Color(0xFF1A237E)
                        : Colors.grey.shade400,
                  ),
                ),
                SizedBox(height: isSmall ? 6 : 10),
                Text(
                  isActive ? 'Déposez ici !' : 'Glissez un utilisateur',
                  style: TextStyle(
                    color: isActive
                        ? const Color(0xFF1A237E)
                        : Colors.grey.shade600,
                    fontWeight: FontWeight.bold,
                    fontSize: isSmall ? 10 : 12,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (!isVerySmallHeight) ...[
                  SizedBox(height: isSmall ? 2 : 3),
                  Text(
                    'Drag & Drop',
                    style: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: isSmall ? 8 : 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }


  // Carte utilisateur
  Widget _buildUserCard(User user, BoxConstraints constraints) {
    final isSmall = constraints.maxWidth < 200;
    final isVerySmall = constraints.maxWidth < 160;

    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {},
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isSmall ? 6 : 10,
              vertical: isSmall ? 6 : 8,
            ),
            child: Row(
              children: [
                // Avatar
                Container(
                  width: isSmall ? 28 : 32,
                  height: isSmall ? 28 : 32,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF1A237E),
                        Color(0xFF0D47A1),
                      ],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1A237E).withOpacity(0.25),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isSmall ? 12 : 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                SizedBox(width: isSmall ? 6 : 10),

                // Infos utilisateur
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isSmall ? 10 : 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1A237E),
                        ),
                      ),
                      if (!isVerySmall) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              Icons.email_outlined,
                              size: 8,
                              color: Colors.grey.shade500,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                user.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isSmall ? 8 : 9,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                SizedBox(width: isSmall ? 4 : 6),

                // Bouton retirer
                Container(
                  width: isSmall ? 24 : 28,
                  height: isSmall ? 24 : 28,
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => _confirmRemove(user),
                      child: Icon(
                        Icons.close_rounded,
                        size: isSmall ? 14 : 16,
                        color: Colors.red.shade400,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Confirmation suppression ville
  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_rounded, color: Colors.orange),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Supprimer la ville',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
        content: Text(
          'Êtes-vous sûr de vouloir supprimer la ville "${city.name}" ?',
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed == true && onDeleteCity != null) {
      await onDeleteCity!(city);
    }
  }

  // Confirmation retrait utilisateur
  Future<void> _confirmRemove(User user) async {
    await onAssign(user.id, null);
  }
}
