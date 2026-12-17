import AVKit
import Photos
import SwiftUI
import UIKit

/// Full-Screen Liquid Glass Photo & Video Gallery (like native iPhone Camera roll):
/// - Guarantees 100% of every photo (including Leica/Polaroid EXIF borders) fits cleanly on screen with zero edge clipping.
/// - Swipe horizontally through ALL photos & 4K videos in your library + bottom thumbnail scrub bar.
/// - Pinch-to-zoom (1x–6x), double-tap 2.5x zoom & pan, 4K video playback, resolution badge, Share, and Delete.
struct InAppGalleryView: View {
    @ObservedObject var camera: CameraManager
    @Environment(\.dismiss) private var dismiss

    @State private var assets: [PHAsset] = []
    @State private var currentIndex: Int = 0
    @State private var showChrome = true
    @State private var currentShareImage: UIImage?
    @State private var showShareSheet = false
    @State private var editorImage: UIImage?
    @State private var editorAsset: PHAsset?
    @State private var showPhotoEditor = false
    @State private var authLimitedOrDenied = false

    private let goldTint = Color(hex: "#FFD60A")

    var body: some View {
        GeometryReader { geo in
            let screenW = geo.size.width
            let screenH = geo.size.height

            ZStack {
                Color.black.ignoresSafeArea()

                if !assets.isEmpty {
                    // Swipeable Full-Screen Pager across ALL Photos & Videos
                    TabView(selection: $currentIndex) {
                        ForEach(Array(assets.enumerated()), id: \.element.localIdentifier) { index, asset in
                            GalleryAssetPageView(
                                asset: asset,
                                containerSize: CGSize(width: screenW, height: screenH),
                                onSingleTap: {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        showChrome.toggle()
                                    }
                                }
                            )
                            .frame(width: screenW, height: screenH)
                            .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(width: screenW, height: screenH)
                    .ignoresSafeArea()
                } else if let fallbackImg = camera.lastCapturedPreviewImage ?? camera.lastCapturedThumbnail {
                    // Instant fallback if Photo Library read permission wasn't granted yet
                    ZoomableImageCanvas(
                        image: fallbackImg,
                        containerSize: CGSize(width: screenW, height: screenH),
                        onSingleTap: {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                showChrome.toggle()
                            }
                        }
                    )
                    .frame(width: screenW, height: screenH)
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 42))
                            .foregroundStyle(.white.opacity(0.45))
                        Text("Chưa có ảnh nào")
                            .font(.headline)
                            .foregroundStyle(.white.opacity(0.8))
                        if authLimitedOrDenied {
                            Text("Hãy cho phép quyền 'Truy cập đầy đủ Thư viện Ảnh' trong Cài đặt để xem toàn bộ ảnh đã chụp.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.6))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 36)
                            Button("Mở Cài đặt") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(goldTint)
                            .foregroundStyle(.black)
                        }
                    }
                }

                // Floating Liquid Glass Top & Bottom Chrome
                if showChrome {
                    VStack(spacing: 0) {
                        topGalleryBar
                            .padding(.horizontal, 12)
                            .padding(.top, 8)

                        Spacer()

                        if !assets.isEmpty {
                            bottomFilmstripBar(screenW: screenW)
                                .padding(.bottom, 10)
                        }
                    }
                    .frame(width: screenW)
                    .transition(.opacity)
                }
            }
            .frame(width: screenW, height: screenH)
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .onAppear {
            loadPhotoLibraryAssets()
        }
        .sheet(isPresented: $showShareSheet) {
            if let shareImg = currentShareImage {
                ActivityShareSheet(items: [shareImg])
                    .presentationDetents([.medium, .large])
            }
        }
        .fullScreenCover(isPresented: $showPhotoEditor) {
            if let img = editorImage {
                PhotoEditorView(
                    originalImage: img,
                    asset: editorAsset,
                    library: camera.lutLibrary,
                    pipeline: camera.pipeline,
                    onSaved: {
                        loadPhotoLibraryAssets()
                    }
                )
            }
        }
    }

    // MARK: - Top Liquid Glass Header

    private var topGalleryBar: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                    Text("Camera")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .liquidGlass()
            }
            .buttonStyle(.plain)

            Spacer()

            // Asset Counter & Resolution Metadata Pill
            if assets.indices.contains(currentIndex) {
                let asset = assets[currentIndex]
                VStack(spacing: 1) {
                    Text("\(currentIndex + 1) / \(assets.count)")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.white)
                    Text(assetInfoText(for: asset))
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(goldTint)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .liquidGlassPanel(cornerRadius: 999)
            }

            Spacer()

            // Edit LUT, Share & Delete Actions
            HStack(spacing: 6) {
                if !assets.indices.contains(currentIndex) || assets[currentIndex].mediaType == .image {
                    Button {
                        openEditorForCurrentPhoto()
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 11.5, weight: .bold))
                            Text("Sửa LUT")
                                .font(.system(size: 11, weight: .black))
                        }
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .frame(height: 34)
                        .liquidGlass(active: true, tint: goldTint)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    prepareShareCurrentAsset()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .liquidGlass()
                }
                .buttonStyle(.plain)

                if assets.indices.contains(currentIndex) {
                    Button {
                        deleteCurrentAsset()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(Color(hex: "#FF453A"))
                            .frame(width: 34, height: 34)
                            .liquidGlass()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Bottom Liquid Glass Thumbnail Scrub Strip

    private func bottomFilmstripBar(screenW: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 6) {
                    ForEach(Array(assets.enumerated()), id: \.element.localIdentifier) { idx, asset in
                        let selected = (idx == currentIndex)
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                currentIndex = idx
                            }
                        } label: {
                            GalleryMiniThumbnailView(asset: asset, isSelected: selected)
                        }
                        .buttonStyle(.plain)
                        .id(idx)
                    }
                }
                .padding(.horizontal, 14)
            }
            .frame(width: screenW - 20, height: 56)
            .padding(.vertical, 6)
            .liquidGlassPanel(cornerRadius: 18)
            .onChange(of: currentIndex) { _, newIdx in
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(newIdx, anchor: .center)
                }
            }
        }
    }

    // MARK: - Fetch All Recent Photos & Videos from iOS Photo Library

    private func loadPhotoLibraryAssets() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if status == .authorized || status == .limited {
            fetchRecentAssets()
        } else {
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                DispatchQueue.main.async {
                    if newStatus == .authorized || newStatus == .limited {
                        self.fetchRecentAssets()
                    } else {
                        self.authLimitedOrDenied = true
                    }
                }
            }
        }
    }

    private func fetchRecentAssets() {
        let opts = PHFetchOptions()
        opts.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        opts.fetchLimit = 120

        let result = PHAsset.fetchAssets(with: opts)
        var list: [PHAsset] = []
        list.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            if asset.mediaType == .image || asset.mediaType == .video {
                list.append(asset)
            }
        }

        // Also ensure any session-created asset IDs are included even under Limited Photos mode
        if list.isEmpty && !camera.recentAssetIDs.isEmpty {
            let sessionFetch = PHAsset.fetchAssets(withLocalIdentifiers: camera.recentAssetIDs, options: nil)
            sessionFetch.enumerateObjects { asset, _, _ in
                list.append(asset)
            }
            list.sort { ($0.creationDate ?? .distantPast) > ($1.creationDate ?? .distantPast) }
        }

        self.assets = list
        self.currentIndex = 0
    }

    private func assetInfoText(for asset: PHAsset) -> String {
        if asset.mediaType == .video {
            let secs = Int(round(asset.duration))
            let h = max(asset.pixelWidth, asset.pixelHeight)
            let tag = h >= 3800 ? "4K VIDEO" : "HD VIDEO"
            return "\(tag) • \(String(format: "%02d:%02d", secs / 60, secs % 60))"
        } else {
            let mp = Double(asset.pixelWidth * asset.pixelHeight) / 1_000_000.0
            return String(format: "%.1f MP • %dx%d", mp, asset.pixelWidth, asset.pixelHeight)
        }
    }

    private func openEditorForCurrentPhoto() {
        if assets.indices.contains(currentIndex) {
            let asset = assets[currentIndex]
            guard asset.mediaType == .image else { return }
            let opts = PHImageRequestOptions()
            opts.deliveryMode = .highQualityFormat
            opts.isNetworkAccessAllowed = true
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFit,
                options: opts
            ) { img, _ in
                if let img {
                    DispatchQueue.main.async {
                        self.editorImage = img
                        self.editorAsset = asset
                        self.showPhotoEditor = true
                    }
                }
            }
        } else if let fallback = camera.lastCapturedPreviewImage ?? camera.lastCapturedThumbnail {
            editorImage = fallback
            editorAsset = nil
            showPhotoEditor = true
        }
    }

    private func prepareShareCurrentAsset() {
        if assets.indices.contains(currentIndex) {
            let asset = assets[currentIndex]
            let opts = PHImageRequestOptions()
            opts.deliveryMode = .highQualityFormat
            opts.isNetworkAccessAllowed = true
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFit,
                options: opts
            ) { img, _ in
                if let img {
                    DispatchQueue.main.async {
                        self.currentShareImage = img
                        self.showShareSheet = true
                    }
                }
            }
        } else if let fallback = camera.lastCapturedPreviewImage ?? camera.lastCapturedThumbnail {
            currentShareImage = fallback
            showShareSheet = true
        }
    }

    private func deleteCurrentAsset() {
        guard assets.indices.contains(currentIndex) else { return }
        let target = assets[currentIndex]
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets([target] as NSArray)
        } completionHandler: { success, _ in
            if success {
                DispatchQueue.main.async {
                    self.assets.removeAll { $0.localIdentifier == target.localIdentifier }
                    if self.currentIndex >= self.assets.count {
                        self.currentIndex = max(0, self.assets.count - 1)
                    }
                    if self.assets.isEmpty {
                        self.dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Individual Full-Screen Asset Page (Photo Zoom/Pan or 4K Video Player)

private struct GalleryAssetPageView: View {
    let asset: PHAsset
    let containerSize: CGSize
    let onSingleTap: () -> Void

    @State private var loadedImage: UIImage?
    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            if asset.mediaType == .video {
                if let player {
                    VideoPlayer(player: player)
                        .frame(width: containerSize.width, height: containerSize.height * 0.78)
                        .onDisappear { player.pause() }
                } else {
                    ProgressView().tint(.white)
                }
            } else if let loadedImage {
                ZoomableImageCanvas(
                    image: loadedImage,
                    containerSize: containerSize,
                    onSingleTap: onSingleTap
                )
            } else {
                ProgressView().tint(.white)
            }
        }
        .frame(width: containerSize.width, height: containerSize.height)
        .onAppear { loadMedia() }
    }

    private func loadMedia() {
        if asset.mediaType == .video {
            let opts = PHVideoRequestOptions()
            opts.isNetworkAccessAllowed = true
            opts.deliveryMode = .automatic
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: opts) { item, _ in
                if let item {
                    DispatchQueue.main.async {
                        self.player = AVPlayer(playerItem: item)
                    }
                }
            }
        } else {
            let scale = UIScreen.main.scale
            let target = CGSize(
                width: max(containerSize.width * scale * 1.5, 2048),
                height: max(containerSize.height * scale * 1.5, 2048)
            )
            let opts = PHImageRequestOptions()
            opts.deliveryMode = .opportunistic
            opts.resizeMode = .fast
            opts.isNetworkAccessAllowed = true

            PHImageManager.default().requestImage(
                for: asset,
                targetSize: target,
                contentMode: .aspectFit,
                options: opts
            ) { img, _ in
                if let img {
                    DispatchQueue.main.async {
                        self.loadedImage = img
                    }
                }
            }
        }
    }
}

// MARK: - Strict Edge-to-Edge Unclipped Zoomable Image Canvas (1x - 6x Pinch + Double-Tap Zoom)

private struct ZoomableImageCanvas: View {
    let image: UIImage
    let containerSize: CGSize
    let onSingleTap: () -> Void

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    /// Computes exact aspect-fit dimensions strictly inside `containerSize` so
    /// 100% of the photo (and Leica/Polaroid EXIF borders!) is ALWAYS visible at 1x!
    private var fittedImageSize: CGSize {
        let imgW = max(image.size.width, 1)
        let imgH = max(image.size.height, 1)
        let maxW = max(containerSize.width - 8, 100)
        let maxH = max(containerSize.height - 140, 100)
        let aspect = imgW / imgH

        let candidateH = maxW / aspect
        if candidateH <= maxH {
            return CGSize(width: maxW, height: candidateH)
        } else {
            return CGSize(width: maxH * aspect, height: maxH)
        }
    }

    var body: some View {
        let fit = fittedImageSize

        Image(uiImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: fit.width, height: fit.height)
            .scaleEffect(scale)
            .offset(offset)
            .frame(width: containerSize.width, height: containerSize.height)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                    if scale > 1.05 {
                        scale = 1.0
                        lastScale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    } else {
                        scale = 2.5
                        lastScale = 2.5
                    }
                }
            }
            .onTapGesture(count: 1) {
                onSingleTap()
            }
            .gesture(
                MagnificationGesture()
                    .onChanged { val in
                        scale = max(1.0, min(6.0, lastScale * val))
                    }
                    .onEnded { _ in
                        lastScale = scale
                        if scale <= 1.02 {
                            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                                scale = 1.0
                                lastScale = 1.0
                                offset = .zero
                                lastOffset = .zero
                            }
                        }
                    }
            )
            .simultaneousGesture(
                DragGesture()
                    .onChanged { value in
                        guard scale > 1.05 else { return }
                        let maxDX = (fit.width * (scale - 1)) / 2
                        let maxDY = (fit.height * (scale - 1)) / 2
                        let nx = max(-maxDX, min(maxDX, lastOffset.width + value.translation.width))
                        let ny = max(-maxDY, min(maxDY, lastOffset.height + value.translation.height))
                        offset = CGSize(width: nx, height: ny)
                    }
                    .onEnded { _ in
                        lastOffset = offset
                    },
                including: scale > 1.05 ? .all : .none
            )
    }
}

// MARK: - Filmstrip Mini Thumbnail Cell

private struct GalleryMiniThumbnailView: View {
    let asset: PHAsset
    let isSelected: Bool

    @State private var thumb: UIImage?

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if let thumb {
                Image(uiImage: thumb)
                    .resizable()
                    .scaledToFill()
                    .frame(width: isSelected ? 46 : 38, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.12))
                    .frame(width: isSelected ? 46 : 38, height: 48)
            }

            if asset.mediaType == .video {
                Image(systemName: "play.fill")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(3)
                    .background(Color.black.opacity(0.65))
                    .clipShape(Circle())
                    .padding(3)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isSelected ? Color(hex: "#FFD60A") : Color.white.opacity(0.18), lineWidth: isSelected ? 2.0 : 0.7)
        )
        .onAppear {
            let opts = PHImageRequestOptions()
            opts.deliveryMode = .opportunistic
            opts.resizeMode = .fast
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: CGSize(width: 120, height: 140),
                contentMode: .aspectFill,
                options: opts
            ) { img, _ in
                if let img {
                    DispatchQueue.main.async { self.thumb = img }
                }
            }
        }
    }
}

// MARK: - UIKit Share Sheet Wrapper

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
