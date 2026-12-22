package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.mixin.VehicleEntityInvoker;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.vehicle.MinecartTNT;
import net.minecraft.world.entity.vehicle.VehicleEntity;
import net.minecraft.world.item.Items;

/** Removal of boats and minecarts; one copy per version that changes how the game drops them. */
final class VehicleDrops {
    private VehicleDrops() {}

    /** Removes a vehicle and drops it as an item under {@code doEntityDrops}; false for another entity. */
    static boolean remove(Entity entity, ServerLevel level, boolean drops) {
        if (entity instanceof MinecartTNT minecart) {
            // destroy(DamageSource) would prime the TNT of a moving minecart; destroy(Item) only drops it.
            minecart.destroy(level, Items.TNT_MINECART);
        } else if (entity instanceof VehicleEntity vehicle) {
            ((VehicleEntityInvoker) vehicle)
                    .chunklimits$destroy(level, level.damageSources().generic());
        } else {
            return false;
        }
        return true;
    }
}
