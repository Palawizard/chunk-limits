package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.HookTrace;
import fr.palawi.chunklimits.mc.SpawnEggRefund;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.SpawnEggItem;
import net.minecraft.world.item.context.UseOnContext;
import net.minecraft.world.level.Level;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/** The uses of a spawn egg by a player on a block and on a fluid. */
@Mixin(SpawnEggItem.class)
abstract class SpawnEggItemMixin {
    @Inject(method = "useOn", at = @At("HEAD"))
    private void chunklimits$useOn(UseOnContext context, CallbackInfoReturnable<InteractionResult> cir) {
        if (!context.getLevel().isClientSide()) {
            if (HookTrace.enabled()) {
                HookTrace.reached(
                        "spawn-egg-use",
                        context.getItemInHand() + " on "
                                + context.getClickedPos().toShortString());
            }
            SpawnEggRefund.start(context.getItemInHand());
        }
    }

    @Inject(method = "useOn", at = @At("RETURN"))
    private void chunklimits$usedOn(UseOnContext context, CallbackInfoReturnable<InteractionResult> cir) {
        if (!context.getLevel().isClientSide()) {
            SpawnEggRefund.end();
        }
    }

    @Inject(method = "use", at = @At("HEAD"))
    private void chunklimits$use(Level level, Player player, InteractionHand hand, CallbackInfoReturnable<?> cir) {
        if (!level.isClientSide()) {
            SpawnEggRefund.start(player.getItemInHand(hand));
        }
    }

    @Inject(method = "use", at = @At("RETURN"))
    private void chunklimits$used(Level level, Player player, InteractionHand hand, CallbackInfoReturnable<?> cir) {
        if (!level.isClientSide()) {
            SpawnEggRefund.end();
        }
    }
}
