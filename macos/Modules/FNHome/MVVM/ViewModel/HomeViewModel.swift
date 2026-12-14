//
//  HomeViewModel.swift
//  FaceNow
//

import Factory
import Foundation

/// Derives home navigation and startup decisions from shared business repositories.
@MainActor
final class HomeViewModel {

    /// The persisted account and SDK-key owner.
    @Injected(\.userRepo) private var userRepo: UserRepository

    /// The generation lifecycle receiving start, cleanup, and setup failures.
    @Injected(\.generationRepo) private var generationRepo: GenerationRepository

    /// The shared camera authorization and optional virtual-output readiness.
    @Injected(\.virtualCameraRepo) private var virtualCameraRepo: VirtualCameraRepository

    /// Whether account authentication should cover the mounted home content.
    var needsLogin: Bool { !userRepo.canAccessHome }

    /// Whether camera permission permits entry to the generation workspace.
    var canStart: Bool { virtualCameraRepo.canStartSession }

    /// Whether generation startup should display the landing-page progress state.
    var isStarting: Bool { generationRepo.isBusy && !generationRepo.isClosing }

    /// The current startup restriction displayed by the landing page.
    var startUnavailableMessage: String {
        virtualCameraRepo.startUnavailableMessage
    }

    /// Opens the selected input. The repository validates camera availability and cloud credentials.
    func startSession(
        input: GenerationRepository.Input,
        reference: GenerationReference,
        requestedAt: UInt64
    ) async {
        await generationRepo.start(
            input: input,
            initialReference: reference,
            requestedAt: requestedAt
        )
    }

    /// Waits for generation cleanup before clearing the account and returning to sign-in.
    func signOut() async {
        await generationRepo.close()
        do {
            try await userRepo.signOut()
        } catch { generationRepo.showSetupError(error.localizedDescription) }
    }
}
