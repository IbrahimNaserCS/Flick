import SwiftUI

struct Photo:View {
    let image:CGImage
    var body:some View {
        Image(decorative:image,scale:1).resizable().interpolation(.high).scaledToFit()
            .background(.white).clipShape(RoundedRectangle(cornerRadius:5))
            .padding(10).padding(.bottom,5)
            .background(.white,in:RoundedRectangle(cornerRadius:13))
            .overlay(RoundedRectangle(cornerRadius:13).stroke(.black.opacity(0.07)))
            .shadow(color:.black.opacity(0.12),radius:17,y:10)
            .shadow(color:.black.opacity(0.07),radius:3,y:2)
    }
}
struct Flying:View {
    let flight:Flight
    let width:CGFloat
    @State var away = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let sign:CGFloat = flight.keep ? 1 : -1
        Photo(image:flight.image)
            .rotationEffect(.degrees(away && !reduce ? sign*19 : flight.start.width/28))
            .offset(away && !reduce ? CGSize(width:sign*width,height:-85) : flight.start)
            .opacity(away ? 0:1)
            .onAppear { withAnimation(.easeIn(duration:reduce ? 0.12:0.34)) { away = true } }
    }
}
struct KeyButton:View {
    let label:String, key:String, symbol:String, tint:Color
    let action:()->Void
    @State var hover = false
    @Environment(\.isEnabled) var enabled
    var body:some View {
        Button(action:action) {
            HStack(spacing:8) {
                Image(systemName:symbol)
                Text(label).fontWeight(.medium)
                Text(key).font(.system(size:11,weight:.semibold,design:.rounded))
                    .frame(width:21,height:20).background(.white,in:RoundedRectangle(cornerRadius:5))
                    .overlay(RoundedRectangle(cornerRadius:5).stroke(.black.opacity(0.13)))
            }.padding(.horizontal,15).frame(height:42)
             .foregroundStyle(hover && enabled ? tint:Color.primary)
             .background(hover && enabled ? tint.opacity(0.09):Color(white:0.965),in:Capsule())
        }.buttonStyle(.plain).onHover { hover = $0 }.opacity(enabled ? 1:0.38)
    }
}

struct ScanButtonStyle: ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:12,weight:.medium))
            .padding(.horizontal,11).padding(.vertical,6)
            .background(Color(white:configuration.isPressed ? 0.85 : 0.95),in:Capsule())
    }
}

struct FileLocation: View {
    let url: URL
    @State private var showing = false
    @State private var hovering = false
    @State private var copied = false

    var body: some View {
        Button {
            copied = false
            showing.toggle()
        } label: {
            HStack(spacing:4) {
                Text(verbatim:url.lastPathComponent)
                    .lineLimit(1).truncationMode(.middle)
                Image(systemName:"chevron.down").font(.caption2)
            }
            .foregroundStyle(hovering || showing ? Color.accentColor : Color.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Click to see the full file path")
        .accessibilityHint("Show full file path")
        .popover(isPresented:$showing,arrowEdge:.top) { details }
    }

    var details:some View {
            VStack(alignment:.leading,spacing:12) {
                Text("Full file path").font(.headline)
                ViewThatFits(in:.vertical) {
                    pathText
                    ScrollView { pathText }
                }.frame(maxHeight:190)
                HStack {
                    Button {
                        let pasteboard = NSPasteboard.general
                        pasteboard.clearContents()
                        copied = pasteboard.setString(url.path,forType:.string)
                    } label: {
                        Label(copied ? "Copied" : "Copy Path",systemImage:copied ? "checkmark":"doc.on.doc")
                    }
                    Button("Show in Finder") {
                        showing = false
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                    Spacer()
                    Button("Done") { showing = false }.keyboardShortcut(.cancelAction)
                }
            }.padding(18).frame(width:440).foregroundStyle(.primary)
    }

    private var pathText:some View {
        Text(verbatim:url.path)
            .font(.system(size:12,design:.monospaced))
            .textSelection(.enabled).lineLimit(nil)
            .fixedSize(horizontal:false,vertical:true)
            .frame(maxWidth:.infinity,alignment:.leading)
    }
}

struct Board:View {
    @ObservedObject var r:Review
    @State var drag = CGSize.zero
    @State var settings = false
    @State var resetting = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(spacing:0) {
                header.padding(.horizontal,26).padding(.top,32)
                ZStack {
                    if r.busy {
                        VStack(spacing:15) {
                            if r.scanningDeep {
                                Text("Looking for possible screenshots…").font(.headline)
                                ProgressView(r.progress).frame(width:260)
                                Text("Analyzing local images on this Mac").foregroundStyle(.secondary)
                                Button("Cancel") { r.progress.cancel() }.keyboardShortcut(.cancelAction)
                            } else { ProgressView(); Text("Finding screenshots…") }
                        }
                    } else if let shot = r.current {
                        stack(shot)
                    } else { finish }
                    GeometryReader { proxy in
                        ForEach(r.flights) { flight in
                            Flying(flight:flight,width:proxy.size.width+120)
                                .frame(width:proxy.size.width,height:proxy.size.height)
                        }
                    }.allowsHitTesting(false)
                }.padding(.horizontal,72).padding(.vertical,46)
                if let shot = r.current, !r.busy {
                    if let reason = shot.reason {
                        HStack(spacing:8) {
                            Image(systemName:"questionmark.circle.fill").foregroundStyle(.orange)
                            Text(verbatim:reason).font(.system(size:13,weight:.medium)).foregroundStyle(Color.black)
                            Button("Skip") { r.skip() }.buttonStyle(ScanButtonStyle())
                        }.padding(.bottom,6)
                    }
                    HStack(spacing:9) {
                        FileLocation(url:shot.url).id(shot.url).layoutPriority(-1)
                        Text("·")
                        Text(verbatim: DateFormatter.localizedString(from:shot.date,dateStyle:.long,timeStyle:.none))
                        Text("·")
                        Text(r.size(shot.bytes))
                        Button { NSWorkspace.shared.activateFileViewerSelecting([shot.url]) } label:{ Image(systemName:"folder") }.buttonStyle(.plain).help("Show in Finder")
                    }.frame(maxWidth:535).foregroundStyle(.secondary)
                }
                if !r.busy {
                    HStack(spacing:16) {
                        KeyButton(label:"Delete",key:"D",symbol:"trash",tint:.red) { r.decide(false) }.disabled(r.image == nil)
                        KeyButton(label:"Undo",key:"U",symbol:"arrow.uturn.backward",tint:.blue) { r.undo() }.disabled(r.log.isEmpty)
                        KeyButton(label:"Keep",key:"K",symbol:"checkmark",tint:.green) { r.decide(true) }.disabled(r.image == nil)
                    }.padding(.top,21).padding(.bottom,29)
                }
            }
            if r.zoom,let image = r.image {
                Color.white.ignoresSafeArea()
                Image(decorative:image,scale:1).resizable().scaledToFit().padding(16)
                VStack { HStack { Spacer(); Button("Close  Esc") { r.zoom = false } }; Spacer() }.padding(30)
            }
        }.preferredColorScheme(.light)
        .alert("Flick",isPresented:Binding(get:{r.error != nil},set:{if !$0 { r.error = nil }})) { Button("OK") {} } message:{ Text(r.error ?? "") }
        .alert("Reset review history?",isPresented:$resetting) {
            Button("Cancel",role:.cancel) {}
            Button("Reset",role:.destructive) { r.reset() }
        } message:{ Text("This clears review decisions and session undo. Files and Trash stay untouched.") }
        .background(Button("") { settings.toggle() }.keyboardShortcut(",").hidden())
    }
    var header:some View {
        ZStack {
            HStack {
                Image(systemName:"square.stack.3d.up.fill").font(.title3)
                Text("Flick").font(.system(size:21,weight:.bold,design:.rounded))
                Spacer()
                if r.missed > 0 {
                    Button { r.error = "Flick couldn't read \(r.missed) locations or search sources. Check Files and Folders access in System Settings, then refresh." } label:{ Image(systemName:"exclamationmark.triangle") }
                }
                if r.deep || r.keptMode {
                    Button("Back") { r.scan() }.font(.body).help("Return to confirmed screenshots")
                }
                Button { r.scan(r.mode) } label:{ Image(systemName:"arrow.clockwise") }.help("Refresh (⌘R)").keyboardShortcut("r")
                Button { settings.toggle() } label:{ Image(systemName:"gearshape") }.help("Settings").popover(isPresented:$settings) { options }
            }.buttonStyle(.plain).font(.system(size:16)).disabled(r.busy)
            if !r.busy {
                VStack(spacing:8) {
                    HStack(spacing:7) {
                        Text("\(r.queue.count) " + (r.deep ? "possible" : r.keptMode ? "kept" : "confirmed")).fontWeight(.semibold)
                        Text("·  \(r.storage) in Trash").foregroundStyle(.secondary)
                    }.monospacedDigit()
                    Capsule().fill(Color(white:0.92)).frame(width:176,height:4)
                        .overlay(alignment:.leading) {
                            Capsule().fill(.black).frame(width:176*CGFloat(r.log.count)/CGFloat(max(1,r.log.count+r.queue.count)))
                        }
                }
            }
        }.frame(height:42)
    }
    func stack(_ shot:Shot)->some View {
        ZStack {
            if let image = r.image {
                ForEach(Array(r.queue.suffix(3)),id:\.id) { item in
                    let depth = Array(r.queue.suffix(3).reversed()).firstIndex(of:item) ?? 0
                    Photo(image:depth == 0 ? image : r.images[item.id] ?? image)
                        .rotationEffect(.degrees(depth == 0 ? drag.width/28 : depth == 1 ? -3:4))
                        .scaleEffect(depth == 0 ? 1:0.98)
                        .offset(depth == 0 ? drag : CGSize(width:depth == 1 ? -11:14,height:4))
                        .animation(reduce || drag != .zero ? nil:.spring(duration:0.32),value:depth)
                        .transition(reduce ? .opacity:.asymmetric(insertion:.offset(x:r.undoSide*420,y:-60).combined(with:.opacity),removal:.identity))
                }
                if abs(drag.width)>30 {
                    Text(drag.width>0 ? "Keep":"Delete").font(.title.bold()).foregroundStyle(.white).padding()
                        .background(drag.width>0 ? Color.green:Color.red,in:Capsule()).allowsHitTesting(false)
                }
            } else if r.failed.contains(shot.id) {
                VStack(spacing:12) {
                    Text("Preview unavailable").font(.title2)
                    Text(shot.url.lastPathComponent)
                    Button("Skip for now") { r.skip() }
                }
            } else { ProgressView() }
        }.animation(reduce ? nil:.spring(duration:0.34),value:r.returning)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:6).onChanged { drag = $0.translation }.onEnded {
            if abs($0.translation.width)>90 { r.decide($0.translation.width>0,start:$0.translation); drag = .zero }
            else { withAnimation(.spring(duration:0.3)) { drag = .zero } }
        }).onTapGesture { if r.image != nil { r.zoom = true } }
        .help("Drag left to delete or right to keep. Click or press Space to enlarge.")
    }
    var finish:some View {
        VStack(spacing:16) {
            Image(systemName:"checkmark.circle").font(.system(size:48,weight:.light))
            Text(r.deep ? "Deep Scan complete" : r.keptMode ? "Kept stack complete" : "Confirmed stack complete").font(.system(size:32,weight:.bold,design:.rounded))
            Text("\(r.log.count) reviewed  ·  \(r.deleted) deleted  ·  \(r.log.count-r.deleted) kept  ·  \(r.storage) moved to Trash").foregroundStyle(.secondary)
            if !r.deep && !r.keptMode { Text("Deep Scan looks for possible screenshots, including photos and project files.").font(.callout).foregroundStyle(.secondary) }
            if r.skipped > 0 { Text("\(r.skipped) skipped this round") }
            if r.missed > 0 { Text("Some locations were unavailable. Check folder permissions.").foregroundStyle(.secondary) }
            HStack {
                Button(r.mode == .confirmed ? "Refresh" : "Back to confirmed") { r.scan() }
                if !r.deep { deepButton }
                if !r.keptMode && !r.kept.isEmpty { Button("Review kept screenshots") { r.scan(.kept) } }
                Button("Done") { NSApp.terminate(nil) }
            }.buttonStyle(ScanButtonStyle())
        }
    }
    var deepButton:some View {
        Button {
            settings = false
            r.scan(.possible)
        } label: { Label("Deep Scan",systemImage:"magnifyingglass").foregroundStyle(.blue) }
        .help("Review possible screenshots separately. May include photos and project files.")
    }
    var options:some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Settings").font(.headline)
            Picker("Show",selection:$r.sort) {
                Text("Oldest first").tag(0); Text("Newest first").tag(1); Text("Largest first").tag(2); Text("Random").tag(3)
            }
            Toggle("Sound effects",isOn:$r.sound)
            Divider()
            Text("Screenshot folders").bold()
            Text("Flick searches Spotlight and checks your home folder for screenshot names and capture tags. Add folders for other locations.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            if !r.folders.isEmpty {
                ScrollView {
                    ForEach(r.folders,id:\.self) { path in
                        HStack {
                            Text(path).lineLimit(1).truncationMode(.middle).help(path)
                            Spacer()
                            Button("Remove") { r.folders.removeAll { $0 == path }; settings = false; r.scan() }
                        }
                    }
                }.frame(height:90)
            }
            Button("Add folder…") {
                settings = false
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.allowsMultipleSelection = true
                if panel.runModal() == .OK {
                    r.folders = Array(Set(r.folders+panel.urls.map(\.path))).sorted()
                    r.scan()
                }
            }
            Divider()
            if !r.deep { deepButton }
            Text("Deep Scan checks local images on this Mac. Possible screenshots can include photos and project files. D moves the original to Trash.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            if r.mode != .confirmed { Button("Back to confirmed") { settings = false; r.scan() } }
            if !r.keptMode { Button("Review kept screenshots") { settings = false; r.scan(.kept) } }
            Button("Reset review history…") { settings = false; resetting = true }
        }.padding(20).frame(width:325).preferredColorScheme(.light)
    }
}
