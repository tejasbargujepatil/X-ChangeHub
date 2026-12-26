# Room constructs WorkManager's database by reflection before Flutter starts.
# R8 full mode can keep its name while stripping the no-argument constructor.
-keep class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}
