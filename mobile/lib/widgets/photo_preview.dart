import 'dart:io';
import 'package:flutter/foundation.dart'; // <-- IMPORTANTE: Agregar esta línea
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class PhotoThumb extends StatelessWidget {
  final XFile? file;
  final VoidCallback onTap;
  final String label;

  const PhotoThumb({super.key, required this.file, required this.onTap, required this.label});

  @override
  Widget build(BuildContext context) {
    final bool hasFile = file != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 74,
        decoration: BoxDecoration(
          border: Border.all(color: hasFile ? Colors.green : Colors.grey.shade400, width: hasFile ? 2 : 1),
          borderRadius: BorderRadius.circular(8),
          color: hasFile ? Colors.green.shade50 : Colors.grey.shade50,
        ),
        clipBehavior: Clip.antiAlias,
        child: hasFile
            ? Stack(
                fit: StackFit.expand,
                children: [
                  // AQUÍ ESTÁ LA MAGIA: Detecta si es Web o Celular
                  kIsWeb
                      ? Image.network(file!.path, fit: BoxFit.cover)
                      : Image.file(File(file!.path), fit: BoxFit.cover),
                  Positioned(
                    top: 4, right: 4,
                    child: Container(
                      decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
                      padding: const EdgeInsets.all(2),
                      child: const Icon(Icons.check, color: Colors.white, size: 14),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_a_photo, color: Colors.grey),
                  const SizedBox(height: 4),
                  Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
      ),
    );
  }
}

Future<XFile?> pickImageWithChoice(BuildContext context) async {
  final picker = ImagePicker();
  return showModalBottomSheet<XFile>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt),
            title: const Text('Tomar foto'),
            onTap: () async {
              final img = await picker.pickImage(
                source: ImageSource.camera,
                imageQuality: 70,
                maxWidth: 1600,
              );
              if (ctx.mounted) Navigator.pop(ctx, img);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: const Text('Elegir de galería'),
            onTap: () async {
              final img = await picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 70,
                maxWidth: 1600,
              );
              if (ctx.mounted) Navigator.pop(ctx, img);
            },
          ),
        ],
      ),
    ),
  );
}