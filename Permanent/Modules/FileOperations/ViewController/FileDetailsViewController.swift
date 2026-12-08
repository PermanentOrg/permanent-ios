//
//  FileDetailsViewController.swift
//  Permanent
//
//  Created by Lucian Cerbu on 01.03.2021.
//

import UIKit
import SwiftUI

class FileDetailsViewController: BaseViewController<FilePreviewViewModel> {
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return UIDevice.current.userInterfaceIdiom == .phone ? [.portrait] : [.all]
    }
    
    enum CellType {
        case thumbnail
        case segmentedControl
        case name
        case description
        case date
        case location
        case tags
        case uploaded
        case lastModified
        case fileCreated
        case size
        case fileType
        case originalFileName
        case originalFileType
    }
    
    weak var delegate: FilePreviewNavigationControllerDelegate?
    
    var file: FileModel!
    let fileHelper = FileHelper()
    var recordVO: RecordVOData? {
        return viewModel?.recordVO?.recordVO
    }
    
    let topSectionCells: [CellType] = [.thumbnail, .segmentedControl]
    var bottomSectionCells: [CellType] = []
    static let detailsCells: [CellType] = [.uploaded, .lastModified, .fileCreated, .size, .fileType, .originalFileName, .originalFileType]
    private static let infoRowCellIdentifier = "FileInfoRowCell"

    private var showsDetailsTab = false
    /// The Info tab's rows as last built from the record.
    private(set) var infoRows: [FileInfoRowModel] = []
    /// The picture the preview showed when it opened this screen; the picture slot starts with it.
    var openingImage: UIImage?

    let documentInteractionController = UIDocumentInteractionController()
    
    @IBOutlet var collectionView: UICollectionView!
    
    override func viewDidLoad() {
        super.viewDidLoad()

        initUI()
        
        let layout = UICollectionViewFlowLayout()
        layout.itemSize = CGSize(width: UIScreen.main.bounds.width, height: UIScreen.main.bounds.height * 0.45)

        collectionView.collectionViewLayout = layout
        collectionView.backgroundColor = .black
        collectionView.showsVerticalScrollIndicator = false

        collectionView.register(FileDetailsTopCollectionViewCell.nib(), forCellWithReuseIdentifier: FileDetailsTopCollectionViewCell.identifier)
        collectionView.register(FileDetailsMenuCollectionViewCell.nib(), forCellWithReuseIdentifier: FileDetailsMenuCollectionViewCell.identifier)
        collectionView.register(FileDetailsBottomCollectionViewCell.nib(), forCellWithReuseIdentifier: FileDetailsBottomCollectionViewCell.identifier)
        collectionView.register(FileDetailsDateCollectionViewCell.nib(), forCellWithReuseIdentifier: FileDetailsDateCollectionViewCell.identifier)
        collectionView.register(TagsNamesCollectionViewCell.nib(), forCellWithReuseIdentifier: TagsNamesCollectionViewCell.identifier)
        collectionView.register(UICollectionViewCell.self, forCellWithReuseIdentifier: Self.infoRowCellIdentifier)

        let tapAway = UITapGestureRecognizer(target: self, action: #selector(closeKeyboardOnTapAway))
        tapAway.cancelsTouchesInView = false
        tapAway.delegate = self
        view.addGestureRecognizer(tapAway)

        if viewModel == nil {
            viewModel = FilePreviewViewModel(file: file)
            viewModel?.getRecord(file: file, then: { record in
                self.title = record?.recordVO?.displayName
                self.rebuildBottomSection()
                self.collectionView.reloadData()
            })

            title = file.name
        } else {
            title = viewModel!.recordVO?.recordVO?.displayName
        }
        rebuildBottomSection()

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow(_:)), name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
        
        NotificationCenter.default.addObserver(self, selector: #selector(onDidUpdateData(_:)), name: .filePreviewVMDidSaveData, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(onFailedUpdateData(_:)), name: .filePreviewVMSaveDataFailed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(onDidUpdateShares(_:)), name: ShareLinkViewModel.didUpdateSharesNotifName, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(textSizeDidChange), name: UIContentSizeCategory.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(onDidUpdateShares(_:)), name: ShareItemViewModel.didUpdateSharesNotifName, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        view.endEditing(true)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    func initUI() {
        view.backgroundColor = .black
        styleNavBar()
        
        let leftButtonImage: UIImage!
        leftButtonImage = UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(weight: .regular))

        let closeButton = UIBarButtonItem(image: leftButtonImage, style: .plain, target: self, action: #selector(closeButtonAction(_:)))
        closeButton.accessibilityIdentifier = "fileDetailsCloseButton"
        navigationItem.leftBarButtonItem = closeButton

        let shareButton = UIBarButtonItem(image: UIImage(named: "more")!, style: .plain, target: self, action: #selector(showShareMenu(_:)))
        shareButton.accessibilityIdentifier = "fileDetailsShareButton"
        navigationItem.rightBarButtonItem = shareButton
    }
    
    override func styleNavBar() {
        super.styleNavBar()
        
        navigationController?.navigationBar.standardAppearance.backgroundColor = .black
        navigationController?.navigationBar.scrollEdgeAppearance?.backgroundColor = .black
    }
    
    @objc func showShareMenu(_ sender: Any) {
        var menuItems: [FileMenuViewModel.MenuItem] = []
        
        // Share to Permanent - only for files with ownership
        if file.permissions.contains(.ownership) {
            menuItems.append(FileMenuViewModel.MenuItem(type: .shareToPermanent, action: nil))
        }
        
        // Share to another app - for files with share permission (not folders)
        if file.permissions.contains(.share) && file.type.isFolder == false {
            menuItems.append(FileMenuViewModel.MenuItem(type: .shareToAnotherApp, action: { [self] in
                shareWithOtherApps()
            }))
        }
        
        // Publish on the web - for files with delete permission
        if file.permissions.contains(.delete) {
            menuItems.append(FileMenuViewModel.MenuItem(type: .publish, action: { [self] in
                publishAction()
            }))
        }
        
        // Download - for files with read permission (not folders)
        if file.permissions.contains(.read) && file.type.isFolder == false {
            menuItems.append(FileMenuViewModel.MenuItem(type: .download, action: { [weak self] in
                guard let self = self else { return }
                // Store the file reference before dismissing
                let fileToDownload = self.file!
                
                // First dismiss the menu
                if let menuHostingController = self.presentedViewController {
                    menuHostingController.dismiss(animated: true) {
                        // Then dismiss the preview and notify delegate
                        self.navigationController?.dismiss(animated: true) {
                            // Use delegate to request download from MainViewController
                            self.delegate?.filePreviewNavigationControllerRequestsDownload(self, file: fileToDownload)
                        }
                    }
                }
            }))
        }
        
        let swiftUIView = FileMoreMenuView(
            fileViewModel: file,
            menuItems: menuItems,
            onDismiss: { [weak self] in
                // Only dismiss the menu overlay, not the details view
                self?.presentedViewController?.dismiss(animated: true)
            },
            onShareManagementRequested: { [weak self] file in
                // Don't dismiss the details view - just dismiss the menu and present share management on top
                if let hostingController = self?.presentedViewController {
                    hostingController.dismiss(animated: true) {
                        self?.presentShareManagement(for: file)
                    }
                }
            },
            downloadHandler: nil
        )
        
        let hostingController = UIHostingController(rootView: swiftUIView)
        hostingController.modalPresentationStyle = UIModalPresentationStyle.overFullScreen
        hostingController.modalTransitionStyle = UIModalTransitionStyle.crossDissolve
        hostingController.view.backgroundColor = UIColor.clear
        
        present(hostingController, animated: true)
    }
    
    private func presentShareManagement(for file: FileModel) {
        let shareContainerView = ShareContainerView(fileModel: file)
        let hostingController = UIHostingController(rootView: shareContainerView)
        hostingController.modalPresentationStyle = UIModalPresentationStyle.pageSheet
        if #available(iOS 15.0, *) {
            if let sheet = hostingController.sheetPresentationController {
                sheet.detents = [.large()]
                sheet.prefersGrabberVisible = true
            }
        }
        present(hostingController, animated: true)
    }
    
    /// The details screen for a file picked from a list, in the navigation the file preview gives it.
    static func navigation(for file: FileModel, delegate: FilePreviewNavigationControllerDelegate) -> UINavigationController {
        let details = UIViewController.create(withIdentifier: .fileDetailsOnTap, from: .main) as! FileDetailsViewController
        details.file = file
        details.delegate = delegate
        let navigation = FilePreviewNavigationController(rootViewController: details)
        navigation.modalPresentationStyle = .fullScreen
        return navigation
    }

    @objc func closeButtonAction(_ sender: Any) {
        // Hand off to the pager, which dismisses the whole chain in one transition. Dismissing this modal
        // first would briefly reveal the fullscreen preview underneath.
        let hasChanges = (self.navigationController as? FilePreviewNavigationController)?.hasChanges ?? false
        // The X leaves the whole chain; the glide back to the preview belongs to the picture tap only.
        (self.navigationController as? FilePreviewNavigationController)?.closeTransition = nil
        if let delegate = delegate {
            delegate.filePreviewNavigationControllerWillClose(self, hasChanges: hasChanges)
        } else {
            // No delegate wired — still ensure the modal closes rather than getting stuck.
            dismiss(animated: true)
        }
    }

    @objc private func onDidUpdateShares(_ notification: Notification) {
        if let shareLinkVM = notification.object as? ShareLinkViewModel,
           file.recordId == shareLinkVM.fileViewModel.recordId,
           file.folderLinkId == shareLinkVM.fileViewModel.folderLinkId {
            file.accessRole = shareLinkVM.fileViewModel.accessRole
            file.minArchiveVOS = shareLinkVM.fileViewModel.minArchiveVOS
            return
        }

        guard let updatedFileModel = notification.userInfo?["fileModel"] as? FileModel,
              file.recordId == updatedFileModel.recordId,
              file.folderLinkId == updatedFileModel.folderLinkId else {
            return
        }

        file.accessRole = updatedFileModel.accessRole
        file.minArchiveVOS = updatedFileModel.minArchiveVOS
    }
    
    @objc func keyboardWillShow(_ notification: Notification) {
        guard let collectionView = collectionView,
              let keyBoardInfo = notification.userInfo,
              let endFrame = keyBoardInfo[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue,
              let window = collectionView.window
        else { return }
        
        let keyBoardFrame = window.convert(endFrame.cgRectValue, to: collectionView.superview)
        let newBottomInset = collectionView.frame.origin.y + collectionView.frame.size.height - keyBoardFrame.origin.y
        var tableInsets = collectionView.contentInset
        var scrollIndicatorInsets = collectionView.scrollIndicatorInsets
        let oldBottomInset = tableInsets.bottom
        if newBottomInset > oldBottomInset {
            tableInsets.bottom = newBottomInset
            scrollIndicatorInsets.bottom = tableInsets.bottom
            
            UIView.beginAnimations(nil, context: nil)
            UIView.setAnimationDuration((keyBoardInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as! Double))
            UIView.setAnimationCurve(UIView.AnimationCurve(rawValue: (keyBoardInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as! Int))!)
            collectionView.contentInset = tableInsets
            collectionView.scrollIndicatorInsets = scrollIndicatorInsets
            UIView.commitAnimations()
        }
        scrollEditedRowAboveKeyboard(keyboardTop: keyBoardFrame.origin.y)
    }

    /// Keeps the whole box of the row being typed in, and one row gap under it, above the keyboard.
    private func scrollEditedRowAboveKeyboard(keyboardTop: CGFloat) {
        guard let cell = collectionView.visibleCells.first(where: { Self.holdsFirstResponder($0) }) else { return }
        let gap = FileInfoRowModel.rowSpacing(for: .boxed)
        let roomAboveKeyboard = keyboardTop - collectionView.frame.minY
        let wantedOffset = cell.frame.maxY + gap - roomAboveKeyboard
        guard wantedOffset > collectionView.contentOffset.y else { return }
        let largestOffset = collectionView.contentSize.height + collectionView.adjustedContentInset.bottom - collectionView.bounds.height
        collectionView.setContentOffset(CGPoint(x: 0, y: min(wantedOffset, max(largestOffset, 0))), animated: true)
    }

    private static func holdsFirstResponder(_ view: UIView) -> Bool {
        view.isFirstResponder || view.subviews.contains(where: holdsFirstResponder)
    }

    /// A tap outside a text field closes the keyboard; the row saves as it does whenever its field loses focus.
    @objc private func closeKeyboardOnTapAway() {
        view.endEditing(true)
    }

    @objc func keyboardWillHide(_ notification: Notification) {
        let keyBoardInfo = notification.userInfo!
        var tableInsets = collectionView.contentInset
        var scrollIndicatorInsets = collectionView.scrollIndicatorInsets
        tableInsets.bottom = 0
        scrollIndicatorInsets.bottom = tableInsets.bottom
        UIView.beginAnimations(nil, context: nil)
        UIView.setAnimationDuration((keyBoardInfo[UIResponder.keyboardAnimationDurationUserInfoKey] as! Double))
        UIView.setAnimationCurve(UIView.AnimationCurve(rawValue: (keyBoardInfo[UIResponder.keyboardAnimationCurveUserInfoKey] as! Int))!)
        collectionView.contentInset = tableInsets
        collectionView.scrollIndicatorInsets = scrollIndicatorInsets
        UIView.commitAnimations()
    }

    private func share(url: URL) {
        let activityViewController = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        
        // For iPad support
        if let popover = activityViewController.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        
        present(activityViewController, animated: true)
    }
    
    private func segmentedControlChangedAction() -> ((FileDetailsMenuCollectionViewCell) -> Void) {
        return { [weak self] cell in
            guard let strongSelf = self else { return }
            strongSelf.showsDetailsTab = cell.segmentedControl.selectedSegmentIndex != 0
            strongSelf.reloadBottomSection()
        }
    }

    // MARK: - Info tab

    /// The Info tab's cells: the rows, then the tags row.
    static func infoCells(rows: [FileInfoRowModel], hasTags: Bool) -> [CellType] {
        var cells = rows.map { cellType(for: $0.kind) }
        if hasTags {
            cells.append(.tags)
        }
        return cells
    }

    private static func cellType(for kind: FileInfoRowModel.Kind) -> CellType {
        switch kind {
        case .name: return .name
        case .description: return .description
        case .date: return .date
        case .location: return .location
        }
    }

    /// Builds the bottom section's row list from the record for the tab shown.
    private func rebuildBottomSection() {
        if showsDetailsTab {
            bottomSectionCells = Self.detailsCells
            return
        }
        infoRows = (viewModel?.infoRows() ?? []).map(withMeasuredAddress)
        bottomSectionCells = Self.infoCells(rows: infoRows, hasTags: viewModel?.infoTabHasTags ?? false)
    }

    /// Sets how many lines a Location row's address takes at this screen's width, so the row height fits it.
    private func withMeasuredAddress(_ row: FileInfoRowModel) -> FileInfoRowModel {
        guard let address = row.place?.address else { return row }
        var measured = row
        let width = UIScreen.main.bounds.width - 2 * FileInfoRowModel.sideInset
        measured.place?.addressLines = FileInfoRowModel.addressLineCount(address, rowWidth: width, style: row.style, compatibleWith: traitCollection)
        return measured
    }

    func reloadBottomSection() {
        rebuildBottomSection()
        collectionView.reloadSections([1])
    }

    /// A new text size changes how many lines the address takes, so the rows are measured and drawn again.
    @objc private func textSizeDidChange() {
        guard isViewLoaded else { return }
        DispatchQueue.main.async { [weak self] in self?.reloadBottomSection() }
    }

    /// The picture slot at the top of the list, laid out; the opening transition moves the photo into it.
    func pictureImageView() -> UIImageView? {
        pictureCell()?.imageView
    }

    private func pictureCell() -> FileDetailsTopCollectionViewCell? {
        view.layoutIfNeeded()
        collectionView.layoutIfNeeded()
        return collectionView.cellForItem(at: IndexPath(item: 0, section: 0)) as? FileDetailsTopCollectionViewCell
    }

    /// Tells the list behind this screen to refresh when the screen closes, whichever way it was opened.
    private func markChanged() {
        (navigationController as? FilePreviewNavigationController)?.hasChanges = true
    }

    private func infoRowCell(for row: FileInfoRowModel, at indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: Self.infoRowCellIdentifier, for: indexPath)
        cell.backgroundColor = .black
        let mapCoordinates = row.kind == .location ? viewModel?.infoTabMapCoordinates : nil
        cell.contentConfiguration = UIHostingConfiguration {
            FileInfoRow(model: row, mapCoordinates: mapCoordinates, onCommit: { [weak self] typed, done in
                self?.commit(typed, for: row.kind, done: done)
            }, onTap: { [weak self] in
                self?.open(row.kind)
            }, onPlaceTap: { [weak self] in
                self?.openPlaceScreen()
            })
        }
        .margins(.vertical, 0)
        .margins(.horizontal, FileInfoRowModel.sideInset)
        .background(Color.black)
        return cell
    }

    private func commit(_ typed: String, for kind: FileInfoRowModel.Kind, done: @escaping (Bool) -> Void) {
        switch kind {
        case .name: viewModel?.saveName(typed, completion: done)
        case .description: viewModel?.saveDescription(typed, completion: done)
        case .date, .location: done(false)
        }
    }

    private func open(_ kind: FileInfoRowModel.Kind) {
        if kind == .date, WebOnlyDateMessage.stopsEdit(of: file, displayTime: viewModel.map(\.dateRowDisplayTime) ?? file.displayTime) {
            present(WebOnlyDateMessage.host(for: file), animated: true)
            return
        }
        guard viewModel?.isEditable ?? false else { return }
        switch kind {
        case .date: openDateScreen()
        case .location: openLocationScreen()
        case .name, .description: break
        }
    }

    private func openDateScreen() {
        // The record the screen read seeds the sheet; the list row it opened with is stale after a save.
        present(EditDateAndTimeView.host(for: file, record: recordVO) { [weak self] saved in
            self?.dateScreenDidClose(saved: saved)
        }, animated: true)
    }

    /// Back to the preview with the photo gliding into place. A list opened this screen with no preview under it,
    /// so there the list opens the file's preview over it through `showPreview`.
    func pictureTapped() {
        let navigation = navigationController as? FilePreviewNavigationController
        guard navigation?.closeTransition == nil, let delegate else {
            dismiss(animated: true, completion: nil)
            return
        }
        delegate.filePreviewNavigationControllerRequestsPreview(self, file: file, hasChanges: navigation?.hasChanges ?? false)
    }

    /// Opens the file's preview over this screen: the photo glides from the picture slot into the preview, which shows
    /// the same picture, the full size as its loaded photo. The preview's X then closes both screens.
    func showPreview(_ preview: FilePreviewNavigationController) {
        let pager = preview.viewControllers.first as? FilePreviewListViewController
        if let cell = pictureCell(), let image = cell.imageView.image {
            pager?.seedPhoto(image, isFullSize: cell.showsFullSize, size: view.bounds.size)
        }
        preview.openTransition = FileInfoCloseTransition(to: pager?.currentPage?.shownPhotoView)
        preview.transitioningDelegate = preview
        present(preview, animated: true)
    }

    /// After the date screen saved, reads the record again so the Date row shows the new date.
    func dateScreenDidClose(saved: Bool) {
        guard saved else { return }
        viewModel?.getRecord(file: file) { [weak self] _ in
            self?.reloadBottomSection()
            self?.markChanged()
        }
    }

    private func openLocationScreen() {
        guard let viewModel else { return }
        // A save posts the change itself, and the rows reload on it.
        present(ChooseCoordinatesView.host(for: viewModel) { _ in }, animated: true)
    }

    private func openPlaceScreen() {
        guard let viewModel, viewModel.isEditable else { return }
        // A save posts the change itself, and the rows reload on it.
        present(PlaceAddressSheet.host(for: viewModel) { _ in }, animated: true)
    }

    @objc func onDidUpdateData(_ notification: Notification) {
        if let notifVM = notification.object as? FilePreviewViewModel, notifVM.file == viewModel?.file {
            self.title = viewModel?.name
            reloadBottomSection()
            markChanged()
            view.showNotificationBanner(title: "Change was saved".localized())
        }
    }
    
    @objc func onFailedUpdateData(_ notification: Notification) {
        if let notifVM = notification.object as? FilePreviewViewModel, notifVM.file == viewModel?.file {
            view.showNotificationBanner(title: "Failed to save changes".localized(), backgroundColor: .deepRed, textColor: .white)
        }
    }
    
    func shareWithOtherApps() {
        // Check for file using displayName + extension (matches DownloadManagerGCD naming)
        let fileExtension = (file.uploadFileName as NSString).pathExtension
        let fileName = !fileExtension.isEmpty ? "\(file.name).\(fileExtension)" : file.name
        
        if let localURL = fileHelper.url(forFileNamed: FileHelper.recordScopedName(fileName, recordId: file.recordId)) {
            share(url: localURL)
        } else {
            let preparingAlert = UIAlertController(title: "Preparing File..".localized(), message: nil, preferredStyle: .alert)
            preparingAlert.addAction(UIAlertAction(title: .cancel, style: .cancel, handler: { _ in
                self.viewModel?.cancelDownload()
            }))

            present(preparingAlert, animated: true) {
                if let record = self.viewModel?.recordVO {
                    self.viewModel?.download(record, fileType: self.file.type, onFileDownloaded: { url, _ in
                        if let url = url {
                            self.dismiss(animated: true) {
                                self.share(url: url)
                            }
                        } else {
                            self.dismiss(animated: true, completion: nil)
                        }
                    })
                }
            }
        }
    }
    
    func publishAction() {
        let presentPublishView: () -> Void = { [weak self] in
            guard let self = self else { return }
            
            var hostingController: UIHostingController<PublishView>?
            
            let publishView = PublishView(
                fileName: self.file.name,
                isFolder: self.file.type.isFolder,
                thumbnailURL: self.file.thumbnailURL,
                thumbnailURL2000: self.file.thumbnailURL2000,
                onPublish: { [weak self] in
                    hostingController?.dismiss(animated: false) {
                        self?.publish()
                    }
                },
                onDismiss: {
                    hostingController?.dismiss(animated: false)
                }
            )
            
            hostingController = UIHostingController(rootView: publishView)
            hostingController?.modalPresentationStyle = .overFullScreen
            hostingController?.modalTransitionStyle = .crossDissolve
            hostingController?.view.backgroundColor = .clear
            
            if let controller = hostingController {
                self.present(controller, animated: false)
            }
        }
        
        if let presented = presentedViewController {
            presented.dismiss(animated: true) {
                DispatchQueue.main.async {
                    presentPublishView()
                }
            }
        } else {
            presentPublishView()
        }
    }
    
    private func publish() {
        showSpinner()

        // Publish = copy the item into the public workspace root.
        let onPublishResult: (Error?) -> Void = { [weak self] error in
            guard let self = self else { return }
            self.hideSpinner()
            if let error = error {
                self.showErrorAlert(message: error.localizedDescription)
            } else {
                let title = self.file.type.isFolder ? "Folder published successfully".localized() : "File published successfully".localized()
                self.view.showNotificationBanner(height: Constants.Design.bannerHeight, title: title)
            }
        }

        // An own-archive record publishing via the V2 copy resolves its public destination through the
        // archives search. Any resolution failure falls back to the V1 getPublicRoot lookup.
        if viewModel?.canPublishViaStelaCopy == true {
            viewModel?.resolvePublicRootFolderIdV2 { [weak self] publicRootFolderId in
                guard let self = self else { return }
                if let publicRootFolderId = publicRootFolderId {
                    self.viewModel?.copyRecordV2(destinationFolderId: publicRootFolderId, completion: onPublishResult)
                } else {
                    self.publishViaV1PublicRoot(onPublishResult: onPublishResult)
                }
            }
            return
        }

        publishViaV1PublicRoot(onPublishResult: onPublishResult)
    }

    /// The V1 destination lookup, kept as the failsafe for the V2 public-root path. A -1 folderId
    /// routes to relocate rather than posting "-1".
    private func publishViaV1PublicRoot(onPublishResult: @escaping (Error?) -> Void) {
        guard let archiveNbr = AuthenticationManager.shared.session?.selectedArchive?.archiveNbr else {
            hideSpinner()
            showErrorAlert(message: "Unable to publish file")
            return
        }
        let filesRepository = FilesRepository()
        filesRepository.getPublicRoot(archiveNbr: archiveNbr) { [weak self] (folder, error) in
            guard let self = self else { return }
            if let error = error {
                self.hideSpinner()
                self.showErrorAlert(message: error.localizedDescription)
                return
            }
            guard let publicRootFolder = folder else {
                self.hideSpinner()
                self.showErrorAlert(message: "Unable to get public folder")
                return
            }
            if self.viewModel?.canPublishViaStelaCopy == true, publicRootFolder.folderId > 0 {
                self.viewModel?.copyRecordV2(destinationFolderId: String(publicRootFolder.folderId), completion: onPublishResult)
            } else {
                filesRepository.relocate(files: [self.file], folderLinkId: publicRootFolder.folderLinkId, isCopy: true, completion: onPublishResult)
            }
        }
    }
}

// MARK: - UICollectionViewDataSource
extension FileDetailsViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        if section == 0 {
            return topSectionCells.count
        } else if section == 1 {
            return bottomSectionCells.count
        }
        
        return 0
    }
    
    func numberOfSections(in collectionView: UICollectionView) -> Int {
        return 2
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let sectionCellTypes = indexPath.section == 0 ? topSectionCells : bottomSectionCells
        let currentCellType = sectionCellTypes[indexPath.item]
        
        let returnedCell: FileDetailsBaseCollectionViewCell
        
        switch currentCellType {
        case .thumbnail:
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: FileDetailsTopCollectionViewCell.identifier, for: indexPath) as! FileDetailsTopCollectionViewCell
            cell.openingImage = openingImage

            returnedCell = cell
            
        case .segmentedControl:
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: FileDetailsMenuCollectionViewCell.identifier, for: indexPath) as! FileDetailsMenuCollectionViewCell
            cell.segmentedControlAction = segmentedControlChangedAction()
            
            returnedCell = cell
            
        case .name, .description, .date, .location:
            guard let row = infoRows.first(where: { Self.cellType(for: $0.kind) == currentCellType }) else {
                return collectionView.dequeueReusableCell(withReuseIdentifier: Self.infoRowCellIdentifier, for: indexPath)
            }
            return infoRowCell(for: row, at: indexPath)

        case .size, .fileType, .originalFileName, .originalFileType:
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: FileDetailsBottomCollectionViewCell.identifier, for: indexPath) as! FileDetailsBottomCollectionViewCell

            returnedCell = cell

        case .tags:
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: TagsNamesCollectionViewCell.identifier, for: indexPath) as! TagsNamesCollectionViewCell

            returnedCell = cell

        case .uploaded, .lastModified, .fileCreated:
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: FileDetailsDateCollectionViewCell.identifier, for: indexPath) as! FileDetailsDateCollectionViewCell
            
            returnedCell = cell
        }
        
        returnedCell.configure(withViewModel: viewModel!, type: currentCellType)
        
        return returnedCell
    }
}

// MARK: - UICollectionViewDelegateFlowLayout
extension FileDetailsViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        
        let sectionCellTypes = indexPath.section == 0 ? topSectionCells : bottomSectionCells
        let currentCellType = sectionCellTypes[indexPath.item]
        
        if currentCellType == .thumbnail {
            pictureTapped()
        }
        
        // A tap on a row's label, outside its box, does what the box does.
        if currentCellType == .date {
            open(.date)
        }

        if currentCellType == .location {
            open(.location)
        }

        if currentCellType == .tags && viewModel?.isEditable ?? false {
            let tagSetVC = UIViewController.create(withIdentifier: .tagDetails, from: .main) as! TagDetailsViewController
            tagSetVC.delegate = self
            tagSetVC.viewModel = viewModel

            let navigationVC = NavigationController(rootViewController: tagSetVC)
            navigationVC.modalPresentationStyle = .fullScreen
            present(navigationVC, animated: true)
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let sectionCellTypes = indexPath.section == 0 ? topSectionCells : bottomSectionCells
        let currentCellType = sectionCellTypes[indexPath.item]
        
        switch currentCellType {
        case .thumbnail:
            return CGSize(width: UIScreen.main.bounds.width, height: UIScreen.main.bounds.height * 0.45)
            
        case .segmentedControl:
            return CGSize(width: UIScreen.main.bounds.width, height: 40)

        case .name, .description, .date, .location:
            let row = infoRows.first { Self.cellType(for: $0.kind) == currentCellType }
            let hasMap = currentCellType == .location && viewModel?.infoTabMapCoordinates != nil
            let traits = collectionView.traitCollection
            if let row, let place = row.place {
                let height = FileInfoRowModel.locationHeight(
                    for: infoRowStyle, hasCoordinates: row.isSet, placeLines: place.textLines, hasMap: hasMap, compatibleWith: traits
                )
                return CGSize(width: UIScreen.main.bounds.width, height: height)
            }
            let height = FileInfoRowModel.height(for: infoRowStyle, lines: row?.valueLineCount ?? 1, hasMap: hasMap, compatibleWith: traits)
            return CGSize(width: UIScreen.main.bounds.width, height: height)

        case .tags:
            /*
             | - ( tag1 ) - (tag 2) - (tag abc) - |
             | - (aaa) - (bbbv) - (cccc) - |
             | - (aaa) - (bbbv) - (cccc) - |
             */
            
            // Title label height + bottom spacing
            let tagLabelCellHeight: CGFloat = 30
            let tagCellHeight: CGFloat = 35
            let collectionViewWidthConstrains: CGFloat = 45.0
            
            // See TagsNamesCollectionViewCell for more info. 20 extra spacing in chip + 5 interitem spacing.
            let tagAdditionalSpacing: CGFloat = 20 + 5
            
            let tagsName: [String] = viewModel?.recordVO?.recordVO?.tagVOS?.compactMap { $0.name } ?? []
            
            let tagsWidth = tagsName.map {
                NSAttributedString(string: $0, attributes: [NSAttributedString.Key.font: TextFontStyle.style8.font as Any])
            }.map {
                $0.boundingRect(with: CGSize(width: collectionView.bounds.width, height: 30), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).size.width.rounded(.up) + tagAdditionalSpacing
            }
            
            var currentRowWidth: CGFloat = 0
            var currentRowCount: Int = 0
            tagsWidth.forEach { (width) in
                if currentRowWidth + width > (view.frame.width - collectionViewWidthConstrains) {
                    currentRowWidth = width
                    currentRowCount += 1
                } else {
                    if currentRowCount == 0 {
                        currentRowCount += 1
                    }
                    currentRowWidth += width
                }
            }
            // Set tags cell height in regard with screen width and total tag cells width
            let cellHeightByTagsWidth: CGFloat = currentRowCount != 0 ? tagLabelCellHeight + CGFloat(currentRowCount) * tagCellHeight : tagLabelCellHeight + tagCellHeight
            
            return CGSize(width: UIScreen.main.bounds.width, height: cellHeightByTagsWidth)

        default:
            return CGSize(width: UIScreen.main.bounds.width, height: 65)
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
        return 5
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
        guard section == 1, !showsDetailsTab else { return 10 }
        return FileInfoRowModel.rowSpacing(for: infoRowStyle)
    }

    /// Boxed rows for a member with the edit right, plain rows for the others.
    private var infoRowStyle: FileInfoRowModel.Style {
        viewModel?.isEditable ?? false ? .boxed : .plain
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, insetForSectionAt section: Int) -> UIEdgeInsets {
        return UIEdgeInsets(top: 10, left: 0, bottom: 5, right: 0)
    }
}

// MARK: - TagDetailsViewControllerDelegate
extension FileDetailsViewController: TagDetailsViewControllerDelegate {
    func tagDetailsViewControllerDidUpdate(_ tagVC: TagDetailsViewController) {
        reloadBottomSection()
    }
}

// MARK: - UIGestureRecognizerDelegate
extension FileDetailsViewController: UIGestureRecognizerDelegate {
    /// A tap inside a text field is the field's own, caret moves included; every other tap closes the keyboard.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var view = touch.view
        while let current = view {
            if current is UITextField { return false }
            view = current.superview
        }
        return true
    }

    /// The tap-away never blocks a row's button or the list's own selection.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}
