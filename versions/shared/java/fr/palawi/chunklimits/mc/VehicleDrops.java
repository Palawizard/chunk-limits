package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.mixin.BoatInvoker;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.vehicle.AbstractMinecart;
import net.minecraft.world.entity.vehicle.Boat;
import net.minecraft.world.entity.vehicle.MinecartTNT;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;

/** Removal of boats and minecarts; one copy per version that changes how the game drops them. */
final class VehicleDrops {
    private VehicleDrops() {}

    /** Removes a vehicle and drops it as an item under {@code doEntityDrops}; false for another entity. */
    static boolean remove(Entity entity, ServerLevel level, boolean drops) {
        if (entity instanceof MinecartTNT minecart) {
            // destroy(DamageSource) would prime the TNT of a moving minecart.
            if (drops) {
                EntityCalls.drop(minecart, level, new ItemStack(Items.TNT_MINECART));
            }
            minecart.discard();
        } else if (entity instanceof AbstractMinecart minecart) {
            // Removes the minecart, and drops it as an item under doEntityDrops.
            minecart.destroy(level.damageSources().generic());
        } else if (entity instanceof Boat boat) {
            // destroy only drops the boat, and the game checks doEntityDrops before it.
            boat.discard();
            if (drops) {
                ((BoatInvoker) boat).chunklimits$destroy(level.damageSources().generic());
            }
        } else {
            return false;
        }
        return true;
    }
}
