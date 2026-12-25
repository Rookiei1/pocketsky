import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: PocketSkyViewModel
    @State private var showSandboxSheet = false

    var body: some View {
        let env = viewModel.atmosphere

        ZStack {
            // Dynamic 24-hour vertical atmospheric gradient
            LinearGradient(
                colors: [env.topRGB.swiftUIColor, env.bottomRGB.swiftUIColor],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.35), value: env)

            // Full-screen interactive 3D SceneKit diorama
            DioramaSceneView(
                controller: viewModel.sceneController,
                worldID: viewModel.activeWorldID,
                atmosphere: env,
                onTapEasterEgg: {
                    viewModel.triggerEasterEgg()
                }
            )
            .ignoresSafeArea()
            .environment(\.layoutDirection, .leftToRight)

            // Foreground editorial UI
            VStack(spacing: 0) {
                headerSection
                    .padding(.top, 10)
                    .padding(.horizontal, 22)

                // Clear 2-Pill Bar: Weather Source (Local/Live) + Selectable 3D Background World
                HStack(spacing: 8) {
                    Button {
                        if viewModel.weatherMode == .localWeather && viewModel.localWeatherSnapshot == nil {
                            showSandboxSheet = true
                        } else {
                            viewModel.toggleLocalVsCityMode()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: viewModel.weatherMode == .localWeather ? "location.fill" : (viewModel.weatherMode == .sandbox ? "slider.horizontal.3" : "globe"))
                                .font(.system(size: 10.5, weight: .bold))
                            if viewModel.weatherMode == .localWeather {
                                if let city = viewModel.localWeatherSnapshot?.cityName ?? viewModel.homeCity?.name {
                                    Text(L10n.format("Weather: %@", L10n.string(city)))
                                        .lineLimit(1)
                                } else {
                                    Text(L10n.string("Set My City"))
                                        .lineLimit(1)
                                }
                            } else if viewModel.weatherMode == .sandbox {
                                Text(L10n.string("Sandbox Mode"))
                                    .lineLimit(1)
                            } else {
                                Text(L10n.format("%@ Live", viewModel.activeWorldID.displayName))
                                    .lineLimit(1)
                            }
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(
                            (viewModel.weatherMode == .localWeather && viewModel.localWeatherSnapshot == nil)
                                ? Color.orange.opacity(0.45)
                                : Color.black.opacity(0.24),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().stroke(
                                (viewModel.weatherMode == .localWeather && viewModel.localWeatherSnapshot == nil)
                                    ? Color.orange.opacity(0.75)
                                    : Color.white.opacity(0.20),
                                lineWidth: 1
                            )
                        )
                    }

                    Button {
                        showSandboxSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "cube.fill")
                                .font(.system(size: 10, weight: .bold))
                            Text(L10n.format("3D: %@", viewModel.activeWorldID.displayName))
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(Color.black.opacity(0.24), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.20), lineWidth: 1))
                    }

                    Spacer(minLength: 0)
                }
                .padding(.top, 8)
                .padding(.horizontal, 22)

                if let toast = viewModel.toastMessage {
                    Text(toast)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 1))
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer()

                // World Switcher Dots (User's Selected Collection) + Controls
                HStack(spacing: 12) {
                    Button {
                        showSandboxSheet = true
                    } label: {
                        Image(systemName: "globe.americas.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Color.black.opacity(0.28), in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1))
                    }
                    .accessibilityLabel(L10n.string("Worlds and Cities"))

                    Spacer()

                    HStack(spacing: 6) {
                        ForEach(viewModel.selectedWorlds) { world in
                            Button {
                                viewModel.selectWorld(world)
                            } label: {
                                Capsule()
                                    .fill(Color.white.opacity(viewModel.activeWorldID == world ? 1.0 : 0.34))
                                    .frame(width: viewModel.activeWorldID == world ? 20 : 6.5, height: 6.5)
                                    .animation(.spring(response: 0.28, dampingFraction: 0.8), value: viewModel.activeWorldID)
                            }
                            .accessibilityLabel(world.displayName)
                        }
                    }

                    Spacer()

                    Button {
                        viewModel.toggleAudio()
                    } label: {
                        Image(systemName: viewModel.isAudioEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(
                                viewModel.isAudioEnabled
                                    ? Color.blue.opacity(0.45)
                                    : Color.black.opacity(0.28),
                                in: Circle()
                            )
                            .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1))
                    }
                    .accessibilityLabel(L10n.string("Toggle ambient weather sound"))
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 12)

                // World-Specific Signature Bottom UI
                bottomSignatureCard
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)

                // Mandatory Apple Weather Attribution Footer
                if let legalURL = URL(string: viewModel.activeWeatherSnapshot.attributionURLString) {
                    Link(destination: legalURL) {
                        HStack(spacing: 5) {
                            Text(" Weather")
                                .fontWeight(.semibold)
                            Text("·")
                            Text(viewModel.weatherMode == .sandbox ? L10n.string("Sandbox") : viewModel.activeWeatherSnapshot.source.badgeLabel)
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(Color.white.opacity(0.58))
                    }
                    .padding(.bottom, 6)
                }
            }
        }
        .sheet(isPresented: $showSandboxSheet) {
            GodModeSheetView(viewModel: viewModel)
        }
        .task {
            await viewModel.initialSync()
        }
    }

    // MARK: - Header Variants

    @ViewBuilder
    private var headerSection: some View {
        let snap = viewModel.activeWeatherSnapshot
        switch viewModel.activeWorldID {
        case .zermatt:
            let dayTitle = snap.daily.indices.contains(viewModel.zermattSelectedDayIndex)
                ? WorldCatalog.localizedWeekdayFull(snap.daily[viewModel.zermattSelectedDayIndex].weekdayFull)
                : L10n.string("Friday")
            VStack(spacing: 4) {
                Text(dayTitle)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.22), radius: 8, y: 2)
                Text(viewModel.heroSubtitle)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(Color.white.opacity(0.86))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)

        case .peggysCove:
            ZStack {
                HStack {
                    Button {
                        viewModel.selectWorld(viewModel.activeWorldID.previous)
                    } label: {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.16), in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
                    }
                    Spacer()
                }
                Text(viewModel.headerDisplayCityName)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .frame(height: 38)

        case .tokyo, .london, .arabia, .newYork, .kyoto:
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.headerDisplayCityName)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(viewModel.heroSubtitle)
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(Color.white.opacity(0.84))
                        .lineLimit(2)
                }
                Spacer()
                Text("\(viewModel.shownTemperatureC)°")
                    .font(.system(size: 56, weight: .bold))
                    .tracking(-2.0)
                    .foregroundStyle(.white)
            }
            .shadow(color: .black.opacity(0.22), radius: 10, y: 2)
        }
    }

    // MARK: - Bottom Signature Card Variants

    @ViewBuilder
    private var bottomSignatureCard: some View {
        let snap = viewModel.activeWeatherSnapshot
        switch viewModel.activeWorldID {
        case .tokyo, .london, .arabia, .newYork, .kyoto:
            VStack(spacing: 10) {
                HStack {
                    Text(WorldCatalog.formatHourLocalized(viewModel.displayHour))
                        .font(.system(size: 25, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)

                    Spacer()

                    Button {
                        viewModel.togglePlayDay()
                    } label: {
                        HStack(spacing: 8) {
                            Text(L10n.string(viewModel.isPlayingDay ? "Pause" : "Play day"))
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(Color(red: 0.08, green: 0.09, blue: 0.16))
                            ZStack {
                                Circle()
                                    .fill(Color(red: 0.08, green: 0.09, blue: 0.16))
                                    .frame(width: 24, height: 24)
                                Image(systemName: viewModel.isPlayingDay ? "pause.fill" : "play.fill")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.leading, 14)
                        .padding(.trailing, 7)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.95), in: Capsule())
                        .shadow(color: .black.opacity(0.26), radius: 12, y: 4)
                    }
                }

                SineTimeScrubberView(
                    hour: viewModel.displayHour,
                    onScrub: { newHour in
                        viewModel.scrubHour(newHour)
                    },
                    onScrubEnded: {
                        viewModel.saveCurrentStateToWidgetStore()
                    }
                )
            }

        case .zermatt:
            let days = snap.daily
            VStack(spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.format("Snow in %@", viewModel.headerDisplayCityName))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(red: 0.28, green: 0.30, blue: 0.40))
                    Spacer()
                    Text(L10n.format("%lld cm", max(snap.snowDepthCm, 31)))
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(Color(red: 0.08, green: 0.10, blue: 0.18))
                }

                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(Array(days.prefix(7).enumerated()), id: \.offset) { idx, day in
                        let isSelected = idx == viewModel.zermattSelectedDayIndex
                        let barHeight = CGFloat(max(16, min(42, (day.highC + 12) * 2)))
                        Button {
                            viewModel.selectZermattDay(idx)
                        } label: {
                            VStack(spacing: 8) {
                                Text(WorldCatalog.localizedWeekdayShort(forFull: day.weekdayFull, fallback: day.weekdayShort))
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(isSelected ? Color.white.opacity(0.9) : Color(red: 0.48, green: 0.51, blue: 0.62))

                                VStack(spacing: 4) {
                                    Text("\(day.highC)")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(isSelected ? Color.white : Color(red: 0.22, green: 0.24, blue: 0.34))
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: isSelected
                                                    ? [Color(red: 0.45, green: 0.69, blue: 1.0), Color(red: 0.24, green: 0.43, blue: 1.0)]
                                                    : [Color(red: 1.0, green: 0.75, blue: 0.40), Color(red: 0.43, green: 0.64, blue: 1.0)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(width: 9, height: barHeight)
                                }
                                .frame(height: 60, alignment: .bottom)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(isSelected ? Color(red: 0.08, green: 0.10, blue: 0.22) : Color.clear)
                            )
                        }
                    }
                }
            }
            .padding(18)
            .background(Color(red: 0.98, green: 0.985, blue: 1.0).opacity(0.96), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: .black.opacity(0.32), radius: 22, y: 10)

        case .peggysCove:
            let slots = [L10n.string("Now"), L10n.string("6 PM"), L10n.string("9 PM")]
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(viewModel.shownWindKmh)")
                            .font(.system(size: 62, weight: .heavy))
                            .tracking(-2.5)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(L10n.string("km/h"))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.75))
                    }
                    Spacer()
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.13))
                            .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1.5))
                            .frame(width: 66, height: 66)
                        Image(systemName: "location.north.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(.white)
                            .rotationEffect(.degrees(snap.windDirectionDeg))
                            .animation(.spring(response: 0.55, dampingFraction: 0.72), value: snap.windDirectionDeg)
                    }
                }

                Text(viewModel.heroSubtitle)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Color.white.opacity(0.86))
                    .lineLimit(2)

                HStack(spacing: 4) {
                    ForEach(Array(slots.enumerated()), id: \.offset) { idx, label in
                        let active = idx == viewModel.peggySelectedSlotIndex
                        Button {
                            viewModel.selectPeggySlot(idx)
                        } label: {
                            Text(label)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(active ? Color(red: 0.06, green: 0.14, blue: 0.22) : Color.white.opacity(0.84))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(active ? Color.white : Color.clear, in: Capsule())
                        }
                    }
                }
                .padding(4)
                .background(Color.white.opacity(0.14), in: Capsule())
            }
        }
    }
}
