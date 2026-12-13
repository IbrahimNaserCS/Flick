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
                        VStack(spacing:15) { ProgressView(); Text("Finding screenshots…") }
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
                    HStack(spacing:9) {
                        Text(verbatim: DateFormatter.localizedString(from:shot.date,dateStyle:.long,timeStyle:.none))
                        Text("·")
                        Text(r.size(shot.bytes))
                        Button { NSWorkspace.shared.activateFileViewerSelecting([shot.url]) } label:{ Image(systemName:"folder") }.buttonStyle(.plain).help("Show in Finder")
                    }.foregroundStyle(.secondary).help(shot.url.path)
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
                Button { r.scan(r.keptMode) } label:{ Image(systemName:"arrow.clockwise") }.help("Refresh (⌘R)").keyboardShortcut("r")
                Button { settings.toggle() } label:{ Image(systemName:"gearshape") }.help("Settings").popover(isPresented:$settings) { options }
            }.buttonStyle(.plain).font(.system(size:16)).disabled(r.busy)
            if !r.busy {
                VStack(spacing:8) {
                    HStack(spacing:7) {
                        Text(r.keptMode ? "\(r.queue.count) kept to review":"\(r.queue.count) left").fontWeight(.semibold)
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
                    Button("Skip for now") { r.queue.removeLast(); r.skipped += 1; r.preload() }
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
            Text(r.skipped > 0 ? "Review complete" : "All caught up.").font(.system(size:32,weight:.bold,design:.rounded))
            Text("\(r.log.count) reviewed  ·  \(r.deleted) deleted  ·  \(r.log.count-r.deleted) kept  ·  \(r.storage) moved to Trash").foregroundStyle(.secondary)
            if r.skipped > 0 { Text("\(r.skipped) skipped this round") }
            if r.missed > 0 { Text("Some locations were unavailable. Check folder permissions.").foregroundStyle(.secondary) }
            HStack {
                Button(r.keptMode ? "Back to new screenshots":"Refresh") { r.scan() }
                if !r.keptMode && !r.kept.isEmpty { Button("Review kept screenshots") { r.scan(true) } }
                Button("Done") { NSApp.terminate(nil) }
            }
        }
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
            Text("Flick searches Spotlight and checks Desktop, Documents, Pictures and Downloads. Add folders to include unindexed files with screenshot names.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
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
            Button(r.keptMode ? "Review new screenshots":"Review kept screenshots") { settings = false; r.scan(!r.keptMode) }
            Button("Reset review history…") { settings = false; resetting = true }
        }.padding(20).frame(width:325).preferredColorScheme(.light)
    }
}
