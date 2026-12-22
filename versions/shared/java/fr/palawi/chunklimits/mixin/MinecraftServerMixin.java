package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.LimitServer;
import java.util.function.BooleanSupplier;
import net.minecraft.server.MinecraftServer;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * The server run: state made before the levels load, ticked, dropped once the server stopped. The tick
 * is the one of the levels: {@code tickServer} also runs while an empty server is paused (from 1.21.2).
 */
@Mixin(MinecraftServer.class)
abstract class MinecraftServerMixin {
    @Inject(method = "loadLevel", at = @At("HEAD"))
    private void chunklimits$start(CallbackInfo ci) {
        LimitServer.start((MinecraftServer) (Object) this);
    }

    @Inject(method = "tickChildren", at = @At("HEAD"))
    private void chunklimits$tick(BooleanSupplier hasTimeLeft, CallbackInfo ci) {
        LimitServer.serverTick();
    }

    @Inject(method = "stopServer", at = @At("TAIL"))
    private void chunklimits$stop(CallbackInfo ci) {
        LimitServer.stop();
    }
}
