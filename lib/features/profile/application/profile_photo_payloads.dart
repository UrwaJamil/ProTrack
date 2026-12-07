/// The `users/{uid}` writes for the profile photo. Each touches only
/// `photoB64` (the rules refuse a photo write that changes anything
/// else). [delete] stands for `FieldValue.delete()`.
Map<String, Object?> setPhotoUpdate(String photoB64) => {'photoB64': photoB64};

Map<String, Object?> removePhotoUpdate({required Object delete}) => {
  'photoB64': delete,
};
