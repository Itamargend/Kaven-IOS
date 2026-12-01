import Foundation
import UIKit
import Display
import AsyncDisplayKit
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import KavenAbPolls

/// Owner-only A/B poll results screen with Compare and per-version tabs, 95% confidence ranges,
/// votes over time chart, country/language breakdowns, and CSV / Excel (.xlsx) / PNG exports.
final class KavenResultsController: ViewController {
    private let context: AccountContext
    private let anchorMessage: EngineMessage
    private let anchorPoll: TelegramMediaPoll
    private var presentationData: PresentationData
    private var presentationDataDisposable: Disposable?
    private var loadDisposable: Disposable?

    private var report: KavenAbResults.Report?
    private var selectedQuestionIndex: Int = 0
    private var selectedTabIndex: Int = 0

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let questionScroll = UIScrollView()
    private let questionRow = UIStackView()
    private let tabsControl = UISegmentedControl()
    private let bodyStack = UIStackView()
    private let spinner = UIActivityIndicatorView(style: .medium)

    private static let colorA = UIColor(red: 0.165, green: 0.671, blue: 0.933, alpha: 1.0)
    private static let colorB = UIColor(red: 0.180, green: 0.800, blue: 0.443, alpha: 1.0)
    private static let colorN = UIColor(red: 0.557, green: 0.600, blue: 0.643, alpha: 1.0)

    init(context: AccountContext, message: EngineMessage, poll: TelegramMediaPoll) {
        self.context = context
        self.anchorMessage = message
        self.anchorPoll = poll
        self.presentationData = context.sharedContext.currentPresentationData.with { $0 }

        super.init(navigationBarPresentationData: NavigationBarPresentationData(presentationData: self.presentationData))

        self.title = KavenAbStrings.compareVersions
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: KavenAbStrings.resultsExportShort,
            style: .plain,
            target: self,
            action: #selector(self.exportPressed)
        )
        self.statusBar.statusBarStyle = self.presentationData.theme.rootController.statusBarStyle.style

        self.presentationDataDisposable = (context.sharedContext.presentationData
        |> deliverOnMainQueue).start(next: { [weak self] data in
            guard let self else { return }
            self.presentationData = data
            self.title = KavenAbStrings.compareVersions
            self.navigationItem.rightBarButtonItem?.title = KavenAbStrings.resultsExportShort
            self.navigationBar?.updatePresentationData(NavigationBarPresentationData(presentationData: data), transition: .immediate)
            self.applyTheme()
            self.rebuildQuestionChips()
            self.rebuildTabs()
            self.rebuildBody()
        })
    }

    required init(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        self.presentationDataDisposable?.dispose()
        self.loadDisposable?.dispose()
    }

    override func loadDisplayNode() {
        self.displayNode = ASDisplayNode()
        self.displayNodeDidLoad()

        self.scrollView.alwaysBounceVertical = true
        self.scrollView.isHidden = true
        self.displayNode.view.addSubview(self.scrollView)

        self.contentStack.axis = .vertical
        self.contentStack.spacing = 12.0
        self.contentStack.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.addSubview(self.contentStack)

        self.questionScroll.showsHorizontalScrollIndicator = false
        self.questionScroll.isHidden = true
        self.questionRow.axis = .horizontal
        self.questionRow.spacing = 8.0
        self.questionRow.translatesAutoresizingMaskIntoConstraints = false
        self.questionScroll.addSubview(self.questionRow)

        self.tabsControl.addTarget(self, action: #selector(self.tabChanged), for: .valueChanged)

        self.bodyStack.axis = .vertical
        self.bodyStack.spacing = 12.0

        self.contentStack.addArrangedSubview(self.questionScroll)
        self.contentStack.addArrangedSubview(self.tabsControl)
        self.contentStack.addArrangedSubview(self.bodyStack)

        NSLayoutConstraint.activate([
            self.contentStack.topAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.topAnchor, constant: 12.0),
            self.contentStack.leadingAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.leadingAnchor, constant: 14.0),
            self.contentStack.trailingAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.trailingAnchor, constant: -14.0),
            self.contentStack.bottomAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.bottomAnchor, constant: -24.0),
            self.contentStack.widthAnchor.constraint(equalTo: self.scrollView.frameLayoutGuide.widthAnchor, constant: -28.0),

            self.questionScroll.heightAnchor.constraint(equalToConstant: 36.0),
            self.questionRow.topAnchor.constraint(equalTo: self.questionScroll.contentLayoutGuide.topAnchor),
            self.questionRow.bottomAnchor.constraint(equalTo: self.questionScroll.contentLayoutGuide.bottomAnchor),
            self.questionRow.leadingAnchor.constraint(equalTo: self.questionScroll.contentLayoutGuide.leadingAnchor),
            self.questionRow.trailingAnchor.constraint(equalTo: self.questionScroll.contentLayoutGuide.trailingAnchor),
            self.questionRow.widthAnchor.constraint(greaterThanOrEqualTo: self.questionScroll.frameLayoutGuide.widthAnchor),
            self.questionRow.heightAnchor.constraint(equalTo: self.questionScroll.frameLayoutGuide.heightAnchor)
        ])

        self.spinner.translatesAutoresizingMaskIntoConstraints = false
        self.displayNode.view.addSubview(self.spinner)
        NSLayoutConstraint.activate([
            self.spinner.centerXAnchor.constraint(equalTo: self.displayNode.view.centerXAnchor),
            self.spinner.centerYAnchor.constraint(equalTo: self.displayNode.view.centerYAnchor)
        ])
        self.spinner.startAnimating()

        self.applyTheme()

        self.loadDisposable = (KavenAbResults.loadReport(engine: self.context.engine, anchorMessage: self.anchorMessage, poll: self.anchorPoll)
        |> deliverOnMainQueue).start(next: { [weak self] loaded in
            guard let self else { return }
            self.spinner.stopAnimating()
            self.spinner.isHidden = true
            guard let loaded, !loaded.questions.isEmpty else {
                self.navigationController?.popViewController(animated: true)
                return
            }
            self.report = loaded
            if let anchorTag = KavenAbPolls.tag(of: self.anchorPoll) {
                for (idx, q) in loaded.questions.enumerated() where q.questionIndex == anchorTag.questionIndex {
                    self.selectedQuestionIndex = idx
                    break
                }
            }
            self.scrollView.isHidden = false
            self.rebuildQuestionChips()
            self.rebuildTabs()
            self.rebuildBody()
        })
    }

    override func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)
        let topInset = self.navigationLayout(layout: layout).navigationFrame.maxY
        self.scrollView.frame = CGRect(
            x: 0.0,
            y: topInset,
            width: layout.size.width,
            height: max(0.0, layout.size.height - topInset)
        )
        self.scrollView.contentInset = UIEdgeInsets(top: 0.0, left: 0.0, bottom: layout.intrinsicInsets.bottom, right: 0.0)
    }

    private var rtlSemantic: UISemanticContentAttribute {
        return KavenAbStrings.isHebrew ? .forceRightToLeft : .forceLeftToRight
    }

    private func applyTheme() {
        let theme = self.presentationData.theme
        let semantic = self.rtlSemantic
        self.displayNode.view.semanticContentAttribute = semantic
        self.scrollView.semanticContentAttribute = semantic
        self.contentStack.semanticContentAttribute = semantic
        self.questionScroll.semanticContentAttribute = semantic
        self.questionRow.semanticContentAttribute = semantic
        self.tabsControl.semanticContentAttribute = semantic
        self.bodyStack.semanticContentAttribute = semantic
        self.displayNode.backgroundColor = theme.list.blocksBackgroundColor
        self.scrollView.backgroundColor = theme.list.blocksBackgroundColor
        self.spinner.color = theme.list.itemSecondaryTextColor
    }

    @objc private func tabChanged() {
        self.selectedTabIndex = max(0, self.tabsControl.selectedSegmentIndex)
        self.rebuildBody()
    }

    @objc private func questionChipTapped(_ sender: UIButton) {
        if self.selectedQuestionIndex != sender.tag {
            self.selectedQuestionIndex = sender.tag
            self.rebuildQuestionChips()
            self.rebuildTabs()
            self.rebuildBody()
        }
    }

    private func presentSystemController(_ controller: UIViewController) {
        var presenter: UIViewController = self.view.window?.rootViewController ?? self
        while let presented = presenter.presentedViewController {
            presenter = presented
        }
        presenter.present(controller, animated: true, completion: nil)
    }

    @objc private func exportPressed() {
        guard self.report != nil else { return }
        let sheet = UIAlertController(title: KavenAbStrings.resultsExportTitle, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: KavenAbStrings.resultsExportCsv, style: .default, handler: { [weak self] _ in
            self?.runExport(format: 0)
        }))
        sheet.addAction(UIAlertAction(title: KavenAbStrings.resultsExportExcel, style: .default, handler: { [weak self] _ in
            self?.runExport(format: 1)
        }))
        sheet.addAction(UIAlertAction(title: KavenAbStrings.resultsExportImage, style: .default, handler: { [weak self] _ in
            self?.runExport(format: 2)
        }))
        sheet.addAction(UIAlertAction(title: self.presentationData.strings.Common_Cancel, style: .cancel, handler: nil))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = self.view
            pop.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY - 60.0, width: 1.0, height: 1.0)
        }
        self.presentSystemController(sheet)
    }

    private func runExport(format: Int) {
        guard let report = self.report else { return }
        let qIdx = self.selectedQuestionIndex
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let url: URL
                if format == 0 {
                    url = try KavenAbResults.exportCsv(report)
                } else if format == 1 {
                    url = try KavenAbResults.exportXlsx(report)
                } else {
                    url = try KavenAbResults.exportImage(report, questionIndex: qIdx)
                }
                DispatchQueue.main.async {
                    guard let self else { return }
                    let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                    if let pop = activity.popoverPresentationController {
                        pop.sourceView = self.view
                        pop.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.maxY - 60.0, width: 1.0, height: 1.0)
                    }
                    self.presentSystemController(activity)
                }
            } catch {
                DispatchQueue.main.async {
                    guard let self else { return }
                    let alert = UIAlertController(title: nil, message: KavenAbStrings.resultsExportFailed, preferredStyle: .alert)
                    alert.addAction(UIAlertAction(title: self.presentationData.strings.Common_OK, style: .default, handler: nil))
                    self.presentSystemController(alert)
                }
            }
        }
    }

    private func rebuildQuestionChips() {
        for v in self.questionRow.arrangedSubviews {
            self.questionRow.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        guard let report = self.report, report.questions.count > 1 else {
            self.questionScroll.isHidden = true
            return
        }
        self.questionScroll.isHidden = false
        let theme = self.presentationData.theme
        for (idx, q) in report.questions.enumerated() {
            let active = idx == self.selectedQuestionIndex
            var config = UIButton.Configuration.filled()
            config.title = KavenAbStrings.questionNum(q.questionIndex + 1)
            config.baseBackgroundColor = active ? theme.list.itemAccentColor : theme.list.itemBlocksBackgroundColor
            config.baseForegroundColor = active ? .white : theme.list.itemPrimaryTextColor
            config.cornerStyle = .capsule
            config.contentInsets = NSDirectionalEdgeInsets(top: 6.0, leading: 14.0, bottom: 6.0, trailing: 14.0)
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var attrs = incoming
                attrs.font = UIFont.systemFont(ofSize: 13.0, weight: .semibold)
                return attrs
            }
            let btn = UIButton(configuration: config)
            btn.tag = idx
            btn.addTarget(self, action: #selector(self.questionChipTapped(_:)), for: .touchUpInside)
            self.questionRow.addArrangedSubview(btn)
        }
        self.questionRow.addArrangedSubview(UIView())
    }

    private func rebuildTabs() {
        guard let report = self.report else { return }
        let qr = report.questions[self.selectedQuestionIndex]
        self.tabsControl.removeAllSegments()
        self.tabsControl.insertSegment(withTitle: KavenAbStrings.tabCompare, at: 0, animated: false)
        for (idx, vs) in qr.versions.enumerated() {
            self.tabsControl.insertSegment(withTitle: KavenAbStrings.versionDisplayName(vs.version), at: idx + 1, animated: false)
        }
        if self.selectedTabIndex >= self.tabsControl.numberOfSegments {
            self.selectedTabIndex = 0
        }
        self.tabsControl.selectedSegmentIndex = self.selectedTabIndex
    }

    private func rebuildBody() {
        for v in self.bodyStack.arrangedSubviews {
            self.bodyStack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        guard let report = self.report else { return }
        let qr = report.questions[self.selectedQuestionIndex]
        if self.selectedTabIndex == 0 {
            self.buildCompareTab(qr)
        } else {
            let vIdx = min(self.selectedTabIndex - 1, qr.versions.count - 1)
            self.buildVersionTab(qr, version: qr.versions[vIdx])
        }
        self.buildBottomExportButton()
    }

    private func buildCompareTab(_ qr: KavenAbResults.QuestionReport) {
        let theme = self.presentationData.theme
        let textColor = theme.list.itemPrimaryTextColor
        let subColor = theme.list.itemSecondaryTextColor

        // 1. Hero card
        let (heroCard, heroStack) = self.makeCard()
        let testLabel: String
        switch qr.testType {
        case .wording: testLabel = KavenAbStrings.resultsTestWording
        case .picture: testLabel = KavenAbStrings.resultsTestPicture
        case .video: testLabel = KavenAbStrings.resultsTestVideo
        }
        heroStack.addArrangedSubview(self.makeLabel(
            KavenAbStrings.resultsVersionsMeta(testLabel: testLabel, versionCount: qr.versionCount, votes: KavenAbResults.formatInt(qr.totalVotesAllVersions)),
            size: 12.0, weight: .regular, color: subColor
        ))

        if qr.testType == .wording && qr.versions.count >= 2 && qr.versions[0].question != qr.versions[1].question {
            heroStack.addArrangedSubview(self.makeVersionQuestionRow(version: "A", text: qr.versions[0].question, textColor: textColor))
            heroStack.addArrangedSubview(self.makeVersionQuestionRow(version: "B", text: qr.versions[1].question, textColor: textColor))
        } else {
            heroStack.addArrangedSubview(self.makeLabel(qr.versions[0].question, size: 16.0, weight: .semibold, color: textColor))
        }

        // Headline callout
        let callout = UIView()
        callout.layer.cornerRadius = 12.0
        let tintColor = qr.primaryGap.significant
            ? (qr.primaryGap.diffPts > 0 ? Self.colorB : Self.colorA)
            : Self.colorN
        callout.backgroundColor = tintColor.withAlphaComponent(0.11)

        let calloutStack = UIStackView()
        calloutStack.axis = .vertical
        calloutStack.spacing = 6.0
        calloutStack.translatesAutoresizingMaskIntoConstraints = false
        callout.addSubview(calloutStack)
        NSLayoutConstraint.activate([
            calloutStack.topAnchor.constraint(equalTo: callout.topAnchor, constant: 12.0),
            calloutStack.leadingAnchor.constraint(equalTo: callout.leadingAnchor, constant: 14.0),
            calloutStack.trailingAnchor.constraint(equalTo: callout.trailingAnchor, constant: -14.0),
            calloutStack.bottomAnchor.constraint(equalTo: callout.bottomAnchor, constant: -12.0)
        ])

        calloutStack.addArrangedSubview(self.makeLabel(KavenAbResults.formatHeadline(qr.primaryGap), size: 16.0, weight: .bold, color: textColor))
        if !qr.primaryGap.significant {
            let sub = KavenAbStrings.resultsTooCloseSub(
                diff: KavenAbResults.formatSignedPts(qr.primaryGap.diffPts),
                answer: qr.primaryGap.answerText,
                low: KavenAbResults.formatSignedPts(qr.primaryGap.lowPts),
                high: KavenAbResults.formatSignedPts(qr.primaryGap.highPts)
            )
            calloutStack.addArrangedSubview(self.makeLabel(sub, size: 12.5, weight: .regular, color: subColor))
        }

        let gapView = KavenGapIntervalView(gap: qr.primaryGap, mutedColor: subColor)
        gapView.heightAnchor.constraint(equalToConstant: 52.0).isActive = true
        calloutStack.addArrangedSubview(gapView)

        let ciNote = self.makeLabel(KavenAbStrings.resultsConfidenceNote, size: 11.0, weight: .regular, color: subColor)
        ciNote.textAlignment = .center
        calloutStack.addArrangedSubview(ciNote)

        heroStack.addArrangedSubview(callout)
        self.bodyStack.addArrangedSubview(heroCard)

        // 2. Answers by version card
        let (ansCard, ansStack) = self.makeCard()
        ansStack.addArrangedSubview(self.makeSectionHeader(KavenAbStrings.resultsAnswersTitle))

        let legendRow = UIStackView()
        legendRow.axis = .horizontal
        legendRow.spacing = 14.0
        legendRow.alignment = .center
        legendRow.semanticContentAttribute = self.rtlSemantic
        for vs in qr.versions {
            legendRow.addArrangedSubview(self.makeLegendItem(version: vs.version, color: Self.versionColor(vs.version), textColor: subColor))
        }
        legendRow.addArrangedSubview(UIView())
        ansStack.addArrangedSubview(legendRow)

        let answerCount = qr.versions[0].answers.count
        for a in 0 ..< answerCount {
            let ansTitle = self.makeLabel(qr.versions[0].answers[a].text, size: 14.0, weight: .semibold, color: textColor)
            ansStack.addArrangedSubview(ansTitle)
            if a > 0 {
                ansStack.setCustomSpacing(12.0, after: ansStack.arrangedSubviews[ansStack.arrangedSubviews.count - 2])
            }
            for vs in qr.versions {
                let asItem = vs.answers[a]
                ansStack.addArrangedSubview(self.makeAnswerBarRow(
                    tag: String(vs.version),
                    barColor: Self.versionColor(vs.version),
                    stat: asItem,
                    textColor: textColor,
                    subColor: subColor
                ))
            }
        }

        let totalsText = qr.versions.map { vs -> String in
            let lbl = vs.version == "N" ? KavenAbStrings.previewNeutral : String(vs.version)
            return "\(lbl): \(KavenAbResults.formatInt(vs.totalVotes))"
        }.joined(separator: "  ·  ")
        ansStack.addArrangedSubview(self.makeLabel(totalsText, size: 12.0, weight: .regular, color: subColor))
        self.bodyStack.addArrangedSubview(ansCard)

        // 3. Against neutral card (3-version polls only)
        if let aVsN = qr.aVsNeutral, let bVsN = qr.bVsNeutral {
            let (neutralCard, neutralStack) = self.makeCard()
            neutralStack.addArrangedSubview(self.makeSectionHeader(KavenAbStrings.resultsVersusNeutral))
            neutralStack.addArrangedSubview(self.makeVsNeutralRow(version: "A", gap: aVsN, textColor: textColor, subColor: subColor))
            neutralStack.addArrangedSubview(self.makeVsNeutralRow(version: "B", gap: bVsN, textColor: textColor, subColor: subColor))
            self.bodyStack.addArrangedSubview(neutralCard)
        }

        // 4. Votes over time card
        let (chartCard, chartStack) = self.makeCard()
        chartStack.addArrangedSubview(self.makeSectionHeader(KavenAbStrings.resultsOverTime))
        let chart = KavenOverTimeChartView(versions: qr.versions, mutedColor: subColor)
        chart.heightAnchor.constraint(equalToConstant: 175.0).isActive = true
        chartStack.addArrangedSubview(chart)
        self.bodyStack.addArrangedSubview(chartCard)

        // 5. By country card
        let (countryCard, countryStack) = self.makeCard()
        countryStack.addArrangedSubview(self.makeSectionHeader(KavenAbStrings.resultsByCountry))
        self.appendSegmentRows(to: countryStack, rows: qr.countries, hasNeutral: qr.versionCount == 3, textColor: textColor, subColor: subColor)
        self.bodyStack.addArrangedSubview(countryCard)

        // 6. By language card
        let (langCard, langStack) = self.makeCard()
        langStack.addArrangedSubview(self.makeSectionHeader(KavenAbStrings.resultsByLanguage))
        self.appendSegmentRows(to: langStack, rows: qr.languages, hasNeutral: qr.versionCount == 3, textColor: textColor, subColor: subColor)
        self.bodyStack.addArrangedSubview(langCard)
    }

    private func buildVersionTab(_ qr: KavenAbResults.QuestionReport, version vs: KavenAbResults.VersionStat) {
        let theme = self.presentationData.theme
        let textColor = theme.list.itemPrimaryTextColor
        let subColor = theme.list.itemSecondaryTextColor
        let vColor = Self.versionColor(vs.version)

        // 1. Version header + KPI tiles
        let (headerCard, headerStack) = self.makeCard()
        headerStack.addArrangedSubview(self.makeLabel(KavenAbStrings.versionDisplayName(vs.version), size: 12.5, weight: .bold, color: vColor))
        headerStack.addArrangedSubview(self.makeLabel(vs.question, size: 16.0, weight: .semibold, color: textColor))

        let kpiRow = UIStackView()
        kpiRow.axis = .horizontal
        kpiRow.spacing = 10.0
        kpiRow.distribution = .fillEqually
        kpiRow.semanticContentAttribute = self.rtlSemantic
        kpiRow.addArrangedSubview(self.makeKpiBox(
            label: KavenAbStrings.resultsTotalVotes,
            value: KavenAbResults.formatInt(vs.totalVotes),
            sub: nil,
            textColor: textColor,
            subColor: subColor
        ))

        let secondTitle: String
        let secondValue: String
        let secondSub: String?
        if qr.testType == .picture {
            secondTitle = KavenAbStrings.resultsRevealedBeforeVote
            secondValue = KavenAbResults.formatInt(vs.seenCount)
            secondSub = KavenAbResults.formatPct(vs.seenPct)
        } else if qr.testType == .video {
            secondTitle = KavenAbStrings.resultsWatchedBeforeVote
            secondValue = KavenAbResults.formatInt(vs.seenCount)
            secondSub = KavenAbResults.formatPct(vs.seenPct)
        } else {
            let totalAll = max(1, qr.totalVotesAllVersions)
            secondTitle = KavenAbStrings.resultsShareOfTotal
            secondValue = KavenAbResults.formatPct(100.0 * Double(vs.totalVotes) / Double(totalAll))
            secondSub = nil
        }
        kpiRow.addArrangedSubview(self.makeKpiBox(
            label: secondTitle,
            value: secondValue,
            sub: secondSub,
            textColor: textColor,
            subColor: subColor
        ))
        headerStack.addArrangedSubview(kpiRow)
        self.bodyStack.addArrangedSubview(headerCard)

        // 2. Detailed answers
        let (ansCard, ansStack) = self.makeCard()
        ansStack.addArrangedSubview(self.makeSectionHeader(KavenAbStrings.resultsAnswersSingle))
        for asItem in vs.answers {
            let itemStack = UIStackView()
            itemStack.axis = .vertical
            itemStack.spacing = 5.0

            let top = UIStackView()
            top.axis = .horizontal
            top.alignment = .center
            top.semanticContentAttribute = self.rtlSemantic
            top.addArrangedSubview(self.makeLabel(asItem.text, size: 14.5, weight: .semibold, color: textColor))
            let pctLbl = self.makeLabel(KavenAbResults.formatPct(asItem.sharePct), size: 14.5, weight: .bold, color: vColor)
            pctLbl.setContentHuggingPriority(.required, for: .horizontal)
            top.addArrangedSubview(pctLbl)
            itemStack.addArrangedSubview(top)

            let bar = KavenProgressBarView(fraction: CGFloat(asItem.sharePct / 100.0), color: vColor, mutedColor: subColor)
            bar.semanticContentAttribute = self.rtlSemantic
            bar.heightAnchor.constraint(equalToConstant: 8.0).isActive = true
            itemStack.addArrangedSubview(bar)

            let meta = "\(KavenAbStrings.resultsVotesCount(KavenAbResults.formatInt(asItem.votes)))  ·  \(KavenAbStrings.resultsRange(KavenAbResults.formatPct(asItem.lowPct), KavenAbResults.formatPct(asItem.highPct)))"
            itemStack.addArrangedSubview(self.makeLabel(meta, size: 12.0, weight: .regular, color: subColor))
            ansStack.addArrangedSubview(itemStack)
        }
        self.bodyStack.addArrangedSubview(ansCard)

        // 3. Over time chart
        let (chartCard, chartStack) = self.makeCard()
        chartStack.addArrangedSubview(self.makeSectionHeader(KavenAbStrings.resultsOverTime))
        let chart = KavenOverTimeChartView(versions: [vs], mutedColor: subColor)
        chart.heightAnchor.constraint(equalToConstant: 165.0).isActive = true
        chartStack.addArrangedSubview(chart)
        self.bodyStack.addArrangedSubview(chartCard)
    }

    private func buildBottomExportButton() {
        let theme = self.presentationData.theme
        var config = UIButton.Configuration.filled()
        config.title = KavenAbStrings.resultsExportButton
        config.baseBackgroundColor = theme.list.itemAccentColor
        config.baseForegroundColor = .white
        config.cornerStyle = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 13.0, leading: 16.0, bottom: 13.0, trailing: 16.0)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var attrs = incoming
            attrs.font = UIFont.systemFont(ofSize: 15.0, weight: .semibold)
            return attrs
        }
        let btn = UIButton(configuration: config)
        btn.addTarget(self, action: #selector(self.exportPressed), for: .touchUpInside)
        self.bodyStack.addArrangedSubview(btn)
    }

    // MARK: View helpers

    private func makeCard() -> (UIView, UIStackView) {
        let card = UIView()
        card.backgroundColor = self.presentationData.theme.list.itemBlocksBackgroundColor
        card.layer.cornerRadius = 14.0
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 9.0
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14.0),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16.0),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16.0),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14.0)
        ])
        return (card, stack)
    }

    private func makeSectionHeader(_ title: String) -> UILabel {
        return self.makeLabel(title, size: 14.0, weight: .bold, color: self.presentationData.theme.list.itemAccentColor)
    }

    private func makeLabel(_ text: String, size: CGFloat, weight: UIFont.Weight, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = UIFont.systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.textAlignment = KavenAbStrings.isHebrew ? .right : .left
        label.numberOfLines = 0
        return label
    }

    private func makeVersionQuestionRow(version: Character, text: String, textColor: UIColor) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 8.0
        row.semanticContentAttribute = self.rtlSemantic

        let badge = UILabel()
        badge.text = String(version)
        badge.font = UIFont.systemFont(ofSize: 12.0, weight: .bold)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = Self.versionColor(version)
        badge.layer.cornerRadius = 6.0
        badge.clipsToBounds = true
        badge.widthAnchor.constraint(equalToConstant: 22.0).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 22.0).isActive = true

        row.addArrangedSubview(badge)
        row.addArrangedSubview(self.makeLabel(text, size: 14.5, weight: .semibold, color: textColor))
        return row
    }

    private func makeLegendItem(version: Character, color: UIColor, textColor: UIColor) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 5.0
        row.semanticContentAttribute = self.rtlSemantic
        let dot = UIView()
        dot.backgroundColor = color
        dot.layer.cornerRadius = 4.5
        dot.widthAnchor.constraint(equalToConstant: 9.0).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 9.0).isActive = true
        row.addArrangedSubview(dot)
        row.addArrangedSubview(self.makeLabel(KavenAbStrings.versionDisplayName(version), size: 12.0, weight: .semibold, color: textColor))
        return row
    }

    private func makeAnswerBarRow(tag: String, barColor: UIColor, stat: KavenAbResults.AnswerStat, textColor: UIColor, subColor: UIColor) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6.0
        row.semanticContentAttribute = self.rtlSemantic

        let letter = self.makeLabel(tag, size: 12.0, weight: .bold, color: barColor)
        letter.textAlignment = .center
        letter.widthAnchor.constraint(equalToConstant: 16.0).isActive = true
        row.addArrangedSubview(letter)

        let bar = KavenProgressBarView(fraction: CGFloat(stat.sharePct / 100.0), color: barColor, mutedColor: subColor)
        bar.semanticContentAttribute = self.rtlSemantic
        bar.heightAnchor.constraint(equalToConstant: 9.0).isActive = true
        row.addArrangedSubview(bar)

        let pct = self.makeLabel(String(format: "%.1f%%", stat.sharePct), size: 12.5, weight: .bold, color: textColor)
        pct.setContentHuggingPriority(.required, for: .horizontal)
        pct.setContentCompressionResistancePriority(.required, for: .horizontal)
        row.addArrangedSubview(pct)

        let range = self.makeLabel(String(format: "(%.1f–%.1f)", stat.lowPct, stat.highPct), size: 11.0, weight: .regular, color: subColor)
        range.setContentHuggingPriority(.required, for: .horizontal)
        range.setContentCompressionResistancePriority(.required, for: .horizontal)
        row.addArrangedSubview(range)

        return row
    }

    private func makeVsNeutralRow(version: Character, gap: KavenAbResults.GapStat, textColor: UIColor, subColor: UIColor) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8.0
        row.semanticContentAttribute = self.rtlSemantic
        row.addArrangedSubview(self.makeLabel(KavenAbStrings.resultsVsNeutralRow(version), size: 14.0, weight: .semibold, color: textColor))

        let valStr: String
        let valColor: UIColor
        if gap.significant {
            valStr = KavenAbStrings.resultsPointsRange(
                diff: KavenAbResults.formatSignedPts(gap.diffPts),
                low: KavenAbResults.formatSignedPts(gap.lowPts),
                high: KavenAbResults.formatSignedPts(gap.highPts)
            )
            valColor = Self.versionColor(version)
        } else {
            valStr = KavenAbStrings.resultsNoDelta(
                low: KavenAbResults.formatSignedPts(gap.lowPts),
                high: KavenAbResults.formatSignedPts(gap.highPts)
            )
            valColor = subColor
        }
        let right = self.makeLabel(valStr, size: 13.0, weight: gap.significant ? .semibold : .regular, color: valColor)
        right.textAlignment = KavenAbStrings.isHebrew ? .left : .right
        right.setContentHuggingPriority(.required, for: .horizontal)
        row.addArrangedSubview(right)
        return row
    }

    private func appendSegmentRows(to stack: UIStackView, rows: [KavenAbResults.SegmentRow], hasNeutral: Bool, textColor: UIColor, subColor: UIColor) {
        for r in rows {
            let row = UIStackView()
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 8.0
            row.semanticContentAttribute = self.rtlSemantic

            let left = UIStackView()
            left.axis = .vertical
            left.spacing = 2.0
            left.addArrangedSubview(self.makeLabel(KavenAbStrings.segmentName(r.name), size: 14.0, weight: .regular, color: textColor))
            left.addArrangedSubview(self.makeLabel(KavenAbStrings.resultsVotesCount(KavenAbResults.formatInt(r.totalVotes)), size: 11.5, weight: .regular, color: subColor))
            row.addArrangedSubview(left)

            let rightText: String
            if hasNeutral, let sN = r.shareNPct {
                rightText = String(format: "A %.0f%% · B %.0f%% · N %.0f%%", r.shareAPct, r.shareBPct, sN)
            } else {
                rightText = String(format: "A %.0f%%  ·  B %.0f%%", r.shareAPct, r.shareBPct)
            }
            let right = self.makeLabel(rightText, size: 13.0, weight: .semibold, color: textColor)
            right.textAlignment = KavenAbStrings.isHebrew ? .left : .right
            right.setContentHuggingPriority(.required, for: .horizontal)
            row.addArrangedSubview(right)

            stack.addArrangedSubview(row)
        }
    }

    private func makeKpiBox(label: String, value: String, sub: String?, textColor: UIColor, subColor: UIColor) -> UIView {
        let box = UIView()
        box.backgroundColor = subColor.withAlphaComponent(0.10)
        box.layer.cornerRadius = 10.0

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 3.0
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 10.0),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12.0),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12.0),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10.0)
        ])

        stack.addArrangedSubview(self.makeLabel(label, size: 11.5, weight: .regular, color: subColor))
        stack.addArrangedSubview(self.makeLabel(value, size: 20.0, weight: .bold, color: textColor))
        if let sub {
            stack.addArrangedSubview(self.makeLabel(sub, size: 12.0, weight: .semibold, color: Self.colorB))
        }
        return box
    }

    fileprivate static func versionColor(_ version: Character) -> UIColor {
        if version == KavenAbTag.versionA { return Self.colorA }
        if version == KavenAbTag.versionB { return Self.colorB }
        return Self.colorN
    }
}

private final class KavenProgressBarView: UIView {
    private let fraction: CGFloat
    private let fillColor: UIColor
    private let trackColor: UIColor

    init(fraction: CGFloat, color: UIColor, mutedColor: UIColor) {
        self.fraction = max(0.0, min(1.0, fraction))
        self.fillColor = color
        self.trackColor = mutedColor.withAlphaComponent(0.16)
        super.init(frame: .zero)
        self.backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        let r = rect.height / 2.0
        self.trackColor.setFill()
        UIBezierPath(roundedRect: rect, cornerRadius: r).fill()

        let fw = max(rect.height, rect.width * self.fraction)
        let isRtl = self.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let fillRect = CGRect(x: isRtl ? rect.width - fw : 0.0, y: 0.0, width: fw, height: rect.height)
        self.fillColor.setFill()
        UIBezierPath(roundedRect: fillRect, cornerRadius: r).fill()
    }
}

private final class KavenGapIntervalView: UIView {
    private let gap: KavenAbResults.GapStat
    private let mutedColor: UIColor

    init(gap: KavenAbResults.GapStat, mutedColor: UIColor) {
        self.gap = gap
        self.mutedColor = mutedColor
        super.init(frame: .zero)
        self.backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let left: CGFloat = 12.0
        let right = rect.width - 12.0
        if right <= left { return }
        let y: CGFloat = 20.0
        let mid = (left + right) / 2.0
        let half = (right - left) / 2.0
        let maxAbs = max(15.0, ceil(max(abs(self.gap.lowPts), abs(self.gap.highPts)) / 5.0) * 5.0)

        cg.setLineCap(.round)
        cg.setStrokeColor(self.mutedColor.withAlphaComponent(0.24).cgColor)
        cg.setLineWidth(4.0)
        cg.move(to: CGPoint(x: left, y: y))
        cg.addLine(to: CGPoint(x: right, y: y))
        cg.strokePath()

        cg.setStrokeColor(self.mutedColor.cgColor)
        cg.setLineWidth(1.5)
        cg.move(to: CGPoint(x: mid, y: y - 10.0))
        cg.addLine(to: CGPoint(x: mid, y: y + 10.0))
        cg.strokePath()

        let loX = mid + CGFloat(self.gap.lowPts / maxAbs) * half
        let hiX = mid + CGFloat(self.gap.highPts / maxAbs) * half
        let ptX = mid + CGFloat(self.gap.diffPts / maxAbs) * half
        let ciColor: UIColor
        if self.gap.significant {
            ciColor = self.gap.diffPts > 0 ? KavenResultsController.versionColor("B") : KavenResultsController.versionColor("A")
        } else {
            ciColor = KavenResultsController.versionColor("N")
        }

        cg.setStrokeColor(ciColor.cgColor)
        cg.setLineWidth(8.0)
        cg.move(to: CGPoint(x: loX, y: y))
        cg.addLine(to: CGPoint(x: hiX, y: y))
        cg.strokePath()

        ciColor.setFill()
        cg.fillEllipse(in: CGRect(x: ptX - 6.5, y: y - 6.5, width: 13.0, height: 13.0))

        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 11.0, weight: .regular),
            .foregroundColor: self.mutedColor
        ]
        let leftLbl = String(format: "−%.0f", maxAbs) as NSString
        let zeroLbl = "0" as NSString
        let rightLbl = String(format: "+%.0f", maxAbs) as NSString
        let ty: CGFloat = 34.0
        leftLbl.draw(at: CGPoint(x: left, y: ty), withAttributes: attrs)
        let zw = zeroLbl.size(withAttributes: attrs).width
        zeroLbl.draw(at: CGPoint(x: mid - zw / 2.0, y: ty), withAttributes: attrs)
        let rw = rightLbl.size(withAttributes: attrs).width
        rightLbl.draw(at: CGPoint(x: right - rw, y: ty), withAttributes: attrs)
    }
}

private final class KavenOverTimeChartView: UIView {
    private let versions: [KavenAbResults.VersionStat]
    private let mutedColor: UIColor

    init(versions: [KavenAbResults.VersionStat], mutedColor: UIColor) {
        self.versions = versions
        self.mutedColor = mutedColor
        super.init(frame: .zero)
        self.backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext(), !self.versions.isEmpty else { return }
        let padLeft: CGFloat = 40.0
        let padRight: CGFloat = 10.0
        let padTop: CGFloat = 10.0
        let padBottom: CGFloat = 24.0
        let chartW = rect.width - padLeft - padRight
        let chartH = rect.height - padTop - padBottom
        if chartW <= 0.0 || chartH <= 0.0 { return }

        let maxV = max(1, self.versions.map { $0.totalVotes }.max() ?? 1)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: self.mutedColor
        ]

        // Gridlines
        for g in 0 ... 2 {
            let gy = padTop + chartH * (1.0 - CGFloat(g) / 2.0)
            cg.setStrokeColor(self.mutedColor.withAlphaComponent(0.16).cgColor)
            cg.setLineWidth(1.0)
            cg.setLineDash(phase: 0.0, lengths: [])
            cg.move(to: CGPoint(x: padLeft, y: gy))
            cg.addLine(to: CGPoint(x: rect.width - padRight, y: gy))
            cg.strokePath()

            let lbl = (g == 0 ? "0" : (g == 2 ? String(format: "%.1fK", Double(maxV) / 1000.0) : String(format: "%.1fK", Double(maxV) / 2000.0))) as NSString
            let sz = lbl.size(withAttributes: attrs)
            lbl.draw(at: CGPoint(x: padLeft - sz.width - 6.0, y: gy - sz.height / 2.0), withAttributes: attrs)
        }

        // Curves
        for vs in self.versions {
            cg.setStrokeColor(KavenResultsController.versionColor(vs.version).cgColor)
            cg.setLineWidth(2.5)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)
            if vs.version == KavenAbTag.versionNeutral {
                cg.setLineDash(phase: 0.0, lengths: [6.0, 4.0])
            } else {
                cg.setLineDash(phase: 0.0, lengths: [])
            }
            let pts = vs.cumulative24h.count
            for (i, v) in vs.cumulative24h.enumerated() {
                let px = padLeft + chartW * (CGFloat(i) / CGFloat(max(1, pts - 1)))
                let py = padTop + chartH * (1.0 - CGFloat(v) / CGFloat(maxV))
                if i == 0 {
                    cg.move(to: CGPoint(x: px, y: py))
                } else {
                    cg.addLine(to: CGPoint(x: px, y: py))
                }
            }
            cg.strokePath()
        }
        cg.setLineDash(phase: 0.0, lengths: [])

        // X labels
        let xLabels = ["0h", "6h", "12h", "18h", "24h"]
        for (i, label) in xLabels.enumerated() {
            let ns = label as NSString
            let sz = ns.size(withAttributes: attrs)
            let lx = padLeft + chartW * (CGFloat(i) / 4.0)
            let x: CGFloat
            if i == 0 {
                x = lx
            } else if i == xLabels.count - 1 {
                x = lx - sz.width
            } else {
                x = lx - sz.width / 2.0
            }
            ns.draw(at: CGPoint(x: x, y: rect.height - sz.height - 2.0), withAttributes: attrs)
        }
    }
}
